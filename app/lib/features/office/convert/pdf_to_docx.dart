import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../pdf_tools/data/pdf_page_tools.dart' show RawPicture, rebuildPlacedPicture;
import '../../pdf_tools/data/security/pdf_model.dart';
import '../../pdf_tools/data/security/pdf_rewriter.dart';
import '../../reader/data/pdf_page_reader.dart';
import '../../reader/data/pdf_text_edit.dart';
import '../../text_edit/docx/docx_builder.dart' show docxMainNs, emptyStylesXml;
import 'pdf_rows.dart';

// A PDF is a set of pieces of text and pictures at fixed places; Word is a flow of paragraphs. To keep the look, every paragraph gets
// the indent, alignment, line height and the space before it that put it where the PDF had it, a page that is laid out in columns becomes
// a table without borders, and every page ends with a page break. Pure Dart, so it can run in an isolate.

const _emu = 12700;

class _Img {
  const _Img(this.left, this.top, this.w, this.h, this.pic, this.id);
  final double left;
  final double top;
  final double w;
  final double h;
  final RawPicture pic;
  final int id;
}

class _PageData {
  const _PageData(this.w, this.h, this.lines, this.images);
  final double w;
  final double h;
  final List<PdfLine> lines;
  final List<_Img> images;
}

/// A block of a page that is flowed on its own: the whole width, or one column. [left] and [right] are in points.
class _Region {
  _Region(this.left, this.right, this.lines, this.images);
  final double left;
  final double right;
  final List<PdfLine> lines;
  final List<_Img> images;

  bool get isEmpty => lines.isEmpty && images.isEmpty;
}

class _Chunk {
  _Chunk(this.regions, {this.columns = false});
  final List<_Region> regions;
  final bool columns;
}

List<_PageData> _readPages(Uint8List bytes, int maxPages, int maxImages) {
  final file = PdfReader(readPdfDocument(bytes));
  final cache = <int, RawPicture?>{};
  final out = <_PageData>[];
  var imageCount = 0;
  for (final page in file.pages().take(maxPages)) {
    try {
      final read = interpretPage(file, page);
      final geo = read.geometry;
      final w = (geo.rotation == 90 || geo.rotation == 270) ? geo.h : geo.w;
      final h = w / geo.aspect;
      final lines = [for (final b in buildLines(read)) b.line];
      final images = <_Img>[];
      for (final placed in read.images) {
        if (imageCount >= maxImages) break;
        final r = geo.normalize(placed.box);
        final iw = r.width * w, ih = r.height * h;
        // A picture over the whole page is a background; it cannot sit behind the text in a flow.
        if (iw < 6 || ih < 6 || (iw > 0.85 * w && ih > 0.85 * h)) continue;
        final ref = placed.ref;
        final id = ref is PdfRef ? ref.number : -(images.length + 1) * 100000 - out.length;
        final pic = cache.putIfAbsent(id, () => rebuildPlacedPicture(file, ref));
        if (pic == null) continue;
        imageCount++;
        images.add(_Img(r.left * w, r.top * h, iw, ih, pic, id));
      }
      out.add(_PageData(w, h, lines, images));
    } catch (_) {
      out.add(const _PageData(612, 792, [], []));
    }
  }
  return out;
}

// ------------------------------------------------------------------ columns

/// The empty strips between columns of a page, as (left, right) in points. Lines that cross a strip (a title over both columns) do not
/// count against it. A page where the cells of a row line up across the strips is a table, and has none.
List<(double, double)> _gutters(_PageData page) {
  final lines = page.lines;
  if (lines.length < 6) return const [];
  // Lines as wide as the whole text (a title, a footer) would hide the strips between columns, so they are left out of the search; a strip
  // found without them still counts only when the lines that cross it are few.
  final block = lines.map((l) => l.box.right).reduce(math.max) - lines.map((l) => l.box.left).reduce(math.min);
  final narrow = lines.where((l) => l.box.width <= 0.6 * block).toList();
  if (narrow.length < 6) return const [];
  const step = 0.003;
  final bins = (1 / step).ceil() + 1;
  final count = List.filled(bins, 0);
  for (final l in narrow) {
    final from = (l.box.left / step).floor(), to = math.min((l.box.right / step).floor(), bins - 1);
    for (var b = from; b <= to; b++) {
      count[b]++;
    }
  }
  final first = (narrow.map((l) => l.box.left).reduce(math.min) / step).ceil() + 1;
  final last = (narrow.map((l) => l.box.right).reduce(math.max) / step).floor() - 1;
  final found = <(double, double)>[];
  var start = -1;
  void close(int end) {
    if (start >= 0 && end - start + 1 >= 4) found.add((start * step * page.w, (end + 1) * step * page.w));
    start = -1;
  }

  for (var b = first; b <= last; b++) {
    if (count[b] == 0) {
      if (start < 0) start = b;
    } else {
      close(b - 1);
    }
  }
  close(last);

  final valid = [
    for (final g in found)
      if (lines.where((l) => l.box.right * page.w <= g.$1 + 1).length >= 3 && lines.where((l) => l.box.left * page.w >= g.$2 - 1).length >= 3) g,
  ];
  if (valid.isEmpty) return const [];
  int band(PdfLine l) {
    final middle = (l.box.left + l.box.right) / 2 * page.w;
    return valid.where((g) => (g.$1 + g.$2) / 2 < middle).length;
  }

  bool crosses(PdfLine l) => valid.any((g) => l.box.left * page.w < g.$2 - 0.5 && l.box.right * page.w > g.$1 + 0.5);
  final counts = List.filled(valid.length + 1, 0);
  for (final l in lines) {
    if (!crosses(l)) counts[band(l)]++;
  }
  final side = rowsOfLines(lines, page.h).where((r) => r.cells.where((c) => !crosses(c)).map(band).toSet().length > 1).length;
  final fewest = counts.reduce(math.min);
  if (side >= 3 && side >= 0.8 * fewest) return const [];
  return valid;
}

List<_Chunk> _chunksOf(_PageData page, double fullLeft, double fullRight) {
  final gutters = _gutters(page);
  if (gutters.isEmpty) {
    return [
      _Chunk([_Region(fullLeft, fullRight, page.lines, page.images)]),
    ];
  }
  bool crosses(double l, double r) => gutters.any((g) => l < g.$2 - 0.5 && r > g.$1 + 0.5);
  int band(double l, double r) => gutters.where((g) => (g.$1 + g.$2) / 2 < (l + r) / 2).length;

  final entries = <(double, PdfLine?, _Img?)>[for (final l in page.lines) (l.box.top * page.h, l, null), for (final i in page.images) (i.top, null, i)]
    ..sort((a, b) => a.$1.compareTo(b.$1));

  final chunks = <_Chunk>[];
  var runLines = <PdfLine>[], runImages = <_Img>[], spanLines = <PdfLine>[], spanImages = <_Img>[];

  void flushSpan() {
    if (spanLines.isEmpty && spanImages.isEmpty) return;
    chunks.add(_Chunk([_Region(fullLeft, fullRight, spanLines, spanImages)]));
    spanLines = [];
    spanImages = [];
  }

  void flushRun() {
    if (runLines.isEmpty && runImages.isEmpty) return;
    final lines = [for (var i = 0; i <= gutters.length; i++) <PdfLine>[]];
    final images = [for (var i = 0; i <= gutters.length; i++) <_Img>[]];
    for (final l in runLines) {
      lines[band(l.box.left * page.w, l.box.right * page.w)].add(l);
    }
    for (final i in runImages) {
      images[band(i.left, i.left + i.w)].add(i);
    }
    final used = [
      for (var i = 0; i < lines.length; i++)
        if (lines[i].isNotEmpty || images[i].isNotEmpty) i,
    ];
    if (used.length == 1) {
      chunks.add(_Chunk([_Region(fullLeft, fullRight, runLines, runImages)]));
    } else {
      // Each column runs up to where the next one starts, so the cells tile the width.
      double left(int i) => i == 0 ? fullLeft : gutters[i - 1].$2;
      chunks.add(_Chunk([for (final i in used) _Region(left(i), i == gutters.length ? fullRight : left(i + 1), lines[i], images[i])], columns: true));
    }
    runLines = [];
    runImages = [];
  }

  for (final e in entries) {
    final line = e.$2, image = e.$3;
    final spans = line != null ? crosses(line.box.left * page.w, line.box.right * page.w) : crosses(image!.left, image.left + image.w);
    if (spans) {
      flushRun();
      if (line != null) {
        spanLines.add(line);
      } else {
        spanImages.add(image!);
      }
    } else {
      flushSpan();
      if (line != null) {
        runLines.add(line);
      } else {
        runImages.add(image!);
      }
    }
  }
  flushRun();
  flushSpan();
  return chunks;
}

// ------------------------------------------------------------------ writing

final _bullet = RegExp(r'^[\u2022\u00B7\u25AA\u25CF\u25E6\u2023\u2043\-\u2013*]\s*$');

String _esc(String s) =>
    s.replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

int _tw(double pt) => (pt * 20).round();

class _Writer {
  _Writer(this.pageW, this.pageH, this.mL, this.mR, this.mT, this.mB);

  final double pageW;
  final double pageH;
  final double mL;
  final double mR;
  final double mT;
  final double mB;
  final media = <int, (String, RawPicture)>{};
  var _drawing = 0;

  String _run(PdfLine l, String text) {
    final font = switch (l.family) {
      'serif' => 'Times New Roman',
      'mono' => 'Courier New',
      _ => 'Arial',
    };
    final half = math.max(2, (l.fontSize * 2).round());
    final color = l.rgb == 0 ? '' : '<w:color w:val="${l.rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}"/>';
    return '<w:r><w:rPr><w:rFonts w:ascii="$font" w:hAnsi="$font" w:cs="$font"/>${l.bold ? '<w:b/>' : ''}${l.italic ? '<w:i/>' : ''}$color'
        '<w:sz w:val="$half"/><w:szCs w:val="$half"/></w:rPr><w:t xml:space="preserve">${_esc(text)}</w:t></w:r>';
  }

  String _picture(_Img img, double w, double h) {
    final entry = media.putIfAbsent(img.id, () => ('rId${media.length + 10}', img.pic));
    final id = ++_drawing;
    final cx = (w * _emu).round(), cy = (h * _emu).round();
    return '<w:r><w:rPr><w:noProof/><w:sz w:val="2"/></w:rPr><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0"><wp:extent cx="$cx" cy="$cy"/>'
        '<wp:docPr id="$id" name="Picture $id"/><wp:cNvGraphicFramePr/><a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:pic><pic:nvPicPr><pic:cNvPr id="$id" name="Picture $id"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed="${entry.$1}"/>'
        '<a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>';
  }

  /// A paragraph one point high, which holds a page break or keeps two tables apart.
  String marker({bool pageBreak = false}) =>
      '<w:p><w:pPr>${pageBreak ? '<w:pageBreakBefore/>' : ''}<w:spacing w:before="0" w:after="0" w:line="20" w:lineRule="exact"/>'
      '<w:rPr><w:sz w:val="2"/></w:rPr></w:pPr></w:p>';

  /// The paragraphs of one region, flowed from [start] (points from the top of the page). Returns them with where the flow ends.
  (List<String>, double) flow(_PageData page, _Region region, double start) {
    final out = <String>[];
    var cursor = start;
    final regionW = region.right - region.left;
    final rows = rowsOfLines(region.lines, page.h);

    // The size most of the text has, and how far the lines of that text reach: a line that stops short ends its paragraph.
    final weight = <int, int>{};
    for (final r in rows) {
      weight.update(r.fontSize.round(), (n) => n + r.main.text.length, ifAbsent: () => r.main.text.length);
    }
    final body = weight.isEmpty ? 11.0 : weight.entries.reduce((a, b) => b.value > a.value ? b : a).key.toDouble();
    final edge = rows.where((r) => r.cells.length == 1 && (r.fontSize - body).abs() < 1).fold<double>(0, (m, r) => math.max(m, r.right));
    final regionShare = regionW / page.w;

    bool continues(List<PdfRow> para, PdfRow row) {
      final first = para.first, last = para.last;
      if (para.any((r) => r.cells.length > 1) || row.cells.length > 1) return false;
      if ((row.top - last.bottom) * page.h >= 0.45 * last.fontSize) return false;
      if ((last.fontSize - row.fontSize).abs() >= 1 || last.main.bold != row.main.bold) return false;
      if (last.right < edge - 0.12 * regionShare) return false;
      if (_bullet.hasMatch(first.main.text)) return false;
      return para.length == 1 ? row.left >= first.left - 0.06 && row.left <= first.left + 0.02 : (row.left - para[1].left).abs() < 0.02;
    }

    final paras = <List<PdfRow>>[];
    for (final row in rows) {
      if (paras.isNotEmpty && continues(paras.last, row)) {
        paras.last.add(row);
      } else {
        paras.add([row]);
      }
    }

    final items = <(double, String Function())>[];
    for (final para in paras) {
      items.add((para.first.top * page.h, () => _paragraph(page, region, para, () => cursor, (c) => cursor = c, out)));
    }
    for (final img in region.images) {
      items.add((img.top, () => _imageParagraph(region, img, () => cursor, (c) => cursor = c, out)));
    }
    items.sort((a, b) => a.$1.compareTo(b.$1));
    for (final item in items) {
      item.$2();
    }
    return (out, cursor);
  }

  String _paragraph(_PageData page, _Region region, List<PdfRow> para, double Function() cursor, void Function(double) setCursor, List<String> out) {
    final W = page.w, H = page.h;
    final first = para.first, last = para.last;
    final fs = first.fontSize;
    final n = para.length;
    final multi = first.cells.length > 1;
    final regionW = region.right - region.left;
    final pitch = n > 1 ? (last.top - first.top) * H / (n - 1) : fs * 1.2;
    final lineH = math.max(pitch, fs * 1.05);
    final topPt = first.top * H + 0.8 * fs - 0.8 * lineH;
    final before = math.max(0.0, topPt - cursor());
    setCursor(cursor() + before + n * lineH);

    final firstLeft = first.left * W - region.left;
    var left = para.map((r) => r.left * W).reduce(math.min) - region.left;
    final maxRight = para.map((r) => r.right * W).reduce(math.max);
    var firstLine = n > 1 ? firstLeft - left : 0.0;
    var rightInd = 0.0;
    var align = 'left';
    if (!multi) {
      if (n == 1) {
        final rightGap = region.right - first.right * W;
        if ((firstLeft - rightGap).abs() < 0.02 * regionW && firstLeft > 0.1 * regionW) {
          align = 'center';
        } else if (rightGap < 0.02 * regionW && firstLeft > 0.25 * regionW) {
          align = 'right';
        }
      } else {
        final ends = para.take(n - 1).map((r) => r.right * W);
        if (ends.reduce(math.max) - ends.reduce(math.min) < 0.012 * regionW) {
          align = 'both';
          rightInd = math.max(0, region.right - maxRight);
        } else {
          final centers = para.map((r) => (r.left + r.right) / 2 * W);
          if (centers.reduce(math.max) - centers.reduce(math.min) < 0.02 * regionW) align = 'center';
        }
      }
    }
    if (align == 'center') {
      left = 0;
      firstLine = 0;
    } else if (align == 'right') {
      left = 0;
    }

    final tabs = StringBuffer();
    if (multi) {
      for (final c in first.cells.skip(1)) {
        tabs.write('<w:tab w:val="left" w:pos="${_tw(c.box.left * W - region.left)}"/>');
      }
    }
    final runs = StringBuffer();
    for (var i = 0; i < n; i++) {
      if (i > 0) runs.write('<w:r><w:br/></w:r>');
      final cells = para[i].cells;
      for (var c = 0; c < cells.length; c++) {
        if (c > 0) runs.write('<w:r><w:tab/></w:r>');
        runs.write(_run(cells[c], cells[c].text));
      }
    }
    final ind = StringBuffer('<w:ind w:left="${_tw(math.max(0, left))}" w:right="${_tw(rightInd)}"');
    if (firstLine > 1) {
      ind.write(' w:firstLine="${_tw(firstLine)}"');
    } else if (firstLine < -1) {
      ind.write(' w:hanging="${_tw(-firstLine)}"');
    }
    ind.write('/>');
    out.add(
      '<w:p><w:pPr>${tabs.isEmpty ? '' : '<w:tabs>$tabs</w:tabs>'}<w:spacing w:before="${_tw(before)}" w:after="0" w:line="${_tw(lineH)}" w:lineRule="exact"/>'
      '$ind${align == 'left' ? '' : '<w:jc w:val="$align"/>'}</w:pPr>$runs</w:p>',
    );
    return '';
  }

  String _imageParagraph(_Region region, _Img img, double Function() cursor, void Function(double) setCursor, List<String> out) {
    final room = math.max(20.0, region.right - region.left);
    final left = math.max(0.0, img.left - region.left);
    final k = math.min(1.0, (room - left) / img.w);
    final w = img.w * (k > 0 ? k : 1), h = img.h * (k > 0 ? k : 1);
    final before = math.max(0.0, img.top - cursor());
    setCursor(cursor() + before + h);
    out.add(
      '<w:p><w:pPr><w:spacing w:before="${_tw(before)}" w:after="0" w:line="240" w:lineRule="auto"/><w:ind w:left="${_tw(left)}" w:right="0"/>'
      '<w:rPr><w:sz w:val="2"/></w:rPr></w:pPr>${_picture(img, w, h)}</w:p>',
    );
    return '';
  }

  /// Columns side by side as a table without borders; each cell is as wide as the column plus the gap that follows it.
  String table(List<_Region> regions, List<List<String>> cells) {
    final b = StringBuffer(
      '<w:tbl><w:tblPr><w:tblW w:w="${_tw(regions.last.right - mL)}" w:type="dxa"/><w:tblInd w:w="${_tw(regions.first.left - mL)}" w:type="dxa"/>'
      '<w:tblLayout w:type="fixed"/><w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="0" w:type="dxa"/><w:bottom w:w="0" w:type="dxa"/>'
      '<w:right w:w="0" w:type="dxa"/></w:tblCellMar></w:tblPr><w:tblGrid>',
    );
    for (final r in regions) {
      b.write('<w:gridCol w:w="${_tw(r.right - r.left)}"/>');
    }
    b.write('</w:tblGrid><w:tr>');
    for (var i = 0; i < regions.length; i++) {
      b.write('<w:tc><w:tcPr><w:tcW w:w="${_tw(regions[i].right - regions[i].left)}" w:type="dxa"/></w:tcPr>');
      b.write(cells[i].isEmpty ? '<w:p/>' : cells[i].join());
      b.write('</w:tc>');
    }
    b.write('</w:tr></w:tbl>');
    return b.toString();
  }

  Uint8List pack(String body) {
    final document =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document xmlns:w="$docxMainNs" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
        'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
        'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><w:body>$body'
        '<w:sectPr><w:pgSz w:w="${_tw(pageW)}" w:h="${_tw(pageH)}"/><w:pgMar w:top="${_tw(mT)}" w:right="${_tw(mR)}" w:bottom="${_tw(mB)}" '
        'w:left="${_tw(mL)}" w:header="0" w:footer="0" w:gutter="0"/></w:sectPr></w:body></w:document>';
    const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
    const relNs = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
    final rels = StringBuffer('$head<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">')
      ..write('<Relationship Id="rId1" Type="$relNs/styles" Target="styles.xml"/>');
    final types = StringBuffer(
      '$head<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/>'
      '<Default Extension="jpg" ContentType="image/jpeg"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/></Types>',
    );
    final archive = Archive();
    var index = 0;
    for (final e in media.values) {
      final name = 'media/image${++index}.${e.$2.extension == 'jpg' ? 'jpg' : 'png'}';
      rels.write('<Relationship Id="${e.$1}" Type="$relNs/image" Target="$name"/>');
      archive.addFile(ArchiveFile.bytes('word/$name', e.$2.bytes));
    }
    rels.write('</Relationships>');
    const rootRels =
        '$head<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="$relNs/officeDocument" Target="word/document.xml"/></Relationships>';
    archive
      ..addFile(ArchiveFile.bytes('[Content_Types].xml', utf8.encode(types.toString())))
      ..addFile(ArchiveFile.bytes('_rels/.rels', utf8.encode(rootRels)))
      ..addFile(ArchiveFile.bytes('word/document.xml', utf8.encode(document)))
      ..addFile(ArchiveFile.bytes('word/_rels/document.xml.rels', utf8.encode(rels.toString())))
      ..addFile(ArchiveFile.bytes('word/styles.xml', utf8.encode(emptyStylesXml())));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
}

/// A PDF as a Word file that keeps its look: the page size, where every paragraph starts, how it is aligned, the space between lines and
/// paragraphs, columns, fonts, sizes, colours and pictures. Lines, boxes and backgrounds are not carried over. Returns null when the PDF
/// has no text, as a scan does.
Uint8List? pdfToDocxBytes(Uint8List pdf, {int maxPages = 300, int maxImages = 150}) {
  final pages = _readPages(pdf, maxPages, maxImages);
  if (pages.every((p) => p.lines.isEmpty)) return null;
  final first = pages.first;

  var minL = double.infinity, maxR = 0.0, minT = double.infinity, maxB = 0.0;
  for (final p in pages) {
    for (final l in p.lines) {
      minL = math.min(minL, l.box.left * p.w);
      maxR = math.max(maxR, l.box.right * p.w);
      minT = math.min(minT, l.box.top * p.h);
      maxB = math.max(maxB, l.box.bottom * p.h);
    }
    for (final i in p.images) {
      minL = math.min(minL, i.left);
      maxR = math.max(maxR, i.left + i.w);
      minT = math.min(minT, i.top);
      maxB = math.max(maxB, i.top + i.h);
    }
  }
  var mL = minL.clamp(12.0, 150.0), mR = (first.w - maxR).clamp(12.0, 150.0);
  if (first.w - mL - mR < 100) {
    mL = 72;
    mR = 72;
  }
  final mT = minT.clamp(12.0, 200.0);
  // A little room below the last line so a line that Word sets slightly lower does not start a page of its own.
  final mB = (first.h - maxB - 8).clamp(6.0, 200.0);

  final w = _Writer(first.w, first.h, mL, mR, mT, mB);
  final body = StringBuffer();
  final fullLeft = mL, fullRight = first.w - mR;
  for (var n = 0; n < pages.length; n++) {
    final page = pages[n];
    var cursor = mT;
    if (n > 0) {
      body.write(w.marker(pageBreak: true));
      cursor += 1;
    }
    for (final chunk in _chunksOf(page, fullLeft, fullRight)) {
      if (!chunk.columns) {
        final (xml, end) = w.flow(page, chunk.regions.single, cursor);
        body.writeAll(xml);
        cursor = end;
        continue;
      }
      var end = cursor;
      final cells = <List<String>>[];
      for (final region in chunk.regions) {
        final (xml, e) = w.flow(page, region, cursor);
        cells.add(xml);
        end = math.max(end, e);
      }
      body.write(w.table(chunk.regions, cells));
      body.write(w.marker());
      cursor = end + 1;
    }
  }
  return w.pack(body.toString());
}
