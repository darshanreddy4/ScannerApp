import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'docx_document.dart';
import 'docx_paper.dart' show docxHeadingSizes, docxLineNatural, docxPreviewFamily;

const _black = PdfColor.fromInt(0xFF000000);

/// Makes a PDF of the document as the editor shows it: same page size and margins, text in its look, pictures, tables, lists, header,
/// footer with page numbers and the page border. The words stay real text, so they can be selected and searched.
Future<Uint8List> docxToPdf(DocxDocument doc, {required Future<Uint8List> Function(String asset) loadAsset, String? title}) async {
  pw.Font font(Uint8List bytes) => pw.Font.ttf(bytes.buffer.asByteData(bytes.offsetInBytes, bytes.lengthInBytes));
  final fonts = _Fonts(
    [
      font(await loadAsset('assets/docfonts/Carlito-Regular.ttf')),
      font(await loadAsset('assets/docfonts/Carlito-Bold.ttf')),
      font(await loadAsset('assets/docfonts/Carlito-Italic.ttf')),
      font(await loadAsset('assets/docfonts/Carlito-BoldItalic.ttf')),
    ],
    [font(await loadAsset('assets/fonts/Roboto-Regular.ttf')), font(await loadAsset('assets/fonts/Tajawal-Regular.ttf'))],
  );
  final layout = doc.pageLayout;
  final lines = doc.headerFooterLines();
  final builder = _Builder(doc, layout, fonts);
  var body = builder.blocks(doc.view(), layout.textWidthPt, top: true);
  if (body.isEmpty) body = [pw.SizedBox()];

  final pdf = pw.Document(compress: true, title: title, creator: 'Doculoom');
  pdf.addPage(
    pw.MultiPage(
      maxPages: 5000,
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat(layout.widthPt, layout.heightPt),
        margin: pw.EdgeInsets.fromLTRB(layout.left, layout.top, layout.right, layout.bottom),
        theme: pw.ThemeData.withFont(
          base: fonts.carlito(false, false),
          bold: fonts.carlito(true, false),
          italic: fonts.carlito(false, true),
          boldItalic: fonts.carlito(true, true),
          fontFallback: fonts.fallback,
        ),
        buildBackground: (context) => _chrome(layout, lines.header, lines.footer, fonts, context.pageNumber, context.pagesCount),
      ),
      build: (_) => body,
    ),
  );
  return pdf.save();
}

/// The fonts of the document: Carlito (the look-alike of Calibri that the editor shows) and the standard PDF fonts for text that sets
/// another family and uses only Latin letters. [fallback] covers letters Carlito lacks.
class _Fonts {
  _Fonts(this._carlito, this.fallback);

  final List<pw.Font> _carlito;
  final List<pw.Font> fallback;
  final _courier = [pw.Font.courier(), pw.Font.courierBold(), pw.Font.courierOblique(), pw.Font.courierBoldOblique()];
  final _times = [pw.Font.times(), pw.Font.timesBold(), pw.Font.timesItalic(), pw.Font.timesBoldItalic()];
  final _helvetica = [pw.Font.helvetica(), pw.Font.helveticaBold(), pw.Font.helveticaOblique(), pw.Font.helveticaBoldOblique()];

  static int _slot(bool bold, bool italic) => (bold ? 1 : 0) + (italic ? 2 : 0);

  pw.Font carlito(bool bold, bool italic) => _carlito[_slot(bold, italic)];

  pw.Font pick(String? name, bool bold, bool italic, String text) {
    final family = docxPreviewFamily(name);
    final slot = _slot(bold, italic);
    if (family == 'Carlito' || !text.runes.every((r) => r < 0x100)) return _carlito[slot];
    return switch (family) {
      'monospace' => _courier[slot],
      'serif' => _times[slot],
      _ => _helvetica[slot],
    };
  }
}

pw.TextAlign _textAlign(String align) => switch (align) {
  'center' => pw.TextAlign.center,
  'right' => pw.TextAlign.right,
  'both' => pw.TextAlign.justify,
  _ => pw.TextAlign.left,
};

/// What sits on every page outside the text: the border, the header and the footer.
pw.Widget _chrome(PageLayout layout, List<HfLine> header, List<HfLine> footer, _Fonts fonts, int page, int pages) {
  final width = layout.textWidthPt;
  pw.Widget lines(List<HfLine> list) => pw.SizedBox(
    width: width,
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        for (final line in list)
          pw.Text(
            line.textFor(page, pages),
            textAlign: _textAlign(line.align),
            style: pw.TextStyle(font: fonts.carlito(false, false), fontSize: 11, fontFallback: fonts.fallback),
          ),
      ],
    ),
  );
  final border = layout.border;
  return pw.FullPage(
    ignoreMargins: true,
    child: pw.Stack(
      fit: pw.StackFit.expand,
      children: [
        if (border != null) _border(layout, border),
        if (header.isNotEmpty) pw.Positioned(left: layout.left, top: layout.headerPt, child: lines(header)),
        if (footer.isNotEmpty) pw.Positioned(left: layout.left, bottom: layout.footerPt, child: lines(footer)),
      ],
    ),
  );
}

pw.Widget _border(PageLayout layout, PageBorder b) {
  final space = b.spacePt;
  final side = pw.BorderSide(
    width: math.max(0.5, b.widthPt),
    color: PdfColor.fromInt(0xFF000000 | b.color),
    style: switch (b.style) {
      'dashed' => pw.BorderStyle.dashed,
      'dotted' => pw.BorderStyle.dotted,
      _ => pw.BorderStyle.solid,
    },
  );
  const none = pw.BorderSide(style: pw.BorderStyle.none);
  return pw.Positioned(
    left: b.fromText ? layout.left - space : space,
    top: b.fromText ? layout.top - space : space,
    right: b.fromText ? layout.right - space : space,
    bottom: b.fromText ? layout.bottom - space : space,
    child: pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: b.sides.contains('top') ? side : none,
          left: b.sides.contains('left') ? side : none,
          bottom: b.sides.contains('bottom') ? side : none,
          right: b.sides.contains('right') ? side : none,
        ),
      ),
    ),
  );
}

class _Builder {
  _Builder(this.doc, this.layout, this.fonts);

  final DocxDocument doc;
  final PageLayout layout;
  final _Fonts fonts;
  final _images = <String, pw.MemoryImage?>{};

  /// A picture of the file, or null when it is missing or in a form a PDF cannot hold.
  pw.MemoryImage? _image(String part) => _images.putIfAbsent(part, () {
    final bytes = doc.imageBytes(part);
    if (bytes == null) return null;
    try {
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  });

  /// [width] is the room for text in points. At the top level a page break of a paragraph becomes a new page.
  List<pw.Widget> blocks(List<DocBlock> list, double width, {bool top = false}) {
    final out = <pw.Widget>[];
    for (var i = 0; i < list.length; i++) {
      final b = list[i];
      switch (b) {
        case ParaBlock():
          final prev = i > 0 && list[i - 1] is ParaBlock ? list[i - 1] as ParaBlock : null;
          final next = i + 1 < list.length && list[i + 1] is ParaBlock ? list[i + 1] as ParaBlock : null;
          bool joined(ParaBlock? o) => b.contextual && o != null && o.contextual && o.styleId == b.styleId;
          if (top && b.pageBreakBefore && out.isNotEmpty) out.add(pw.NewPage());
          out.addAll(_para(b, width, top: top, trimTop: joined(prev), trimBottom: joined(next)));
          if (top && b.pageBreakAfter && i < list.length - 1) out.add(pw.NewPage());
        case TableBlock():
          out.add(_table(b, width));
      }
    }
    return out;
  }

  pw.Widget _table(TableBlock t, double width) {
    final columns = t.rows.fold<int>(1, (m, r) => r.length > m ? r.length : m);
    final cell = math.max(40.0, width / columns - 10.8);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Table(
        border: pw.TableBorder.all(color: const PdfColor.fromInt(0xFF7F7F7F), width: 0.5),
        children: [
          for (final row in t.rows)
            pw.TableRow(
              children: [
                for (var c = 0; c < columns; c++)
                  c < row.length
                      ? pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 5.4),
                          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: blocks(row[c], cell)),
                        )
                      : pw.SizedBox(),
              ],
            ),
        ],
      ),
    );
  }

  /// A plain paragraph at the top is a bare text so it can run over to the next page; anything wrapped (indent, list, pictures, centred, in a cell) moves as one piece.
  List<pw.Widget> _para(ParaBlock b, double width, {required bool top, required bool trimTop, required bool trimBottom}) {
    final heading = b.headingLevel;
    final defaultSize = docxHeadingSizes[heading] ?? 11.0;
    double sizeOf(RunSpan s) => s.sizePt ?? defaultSize;
    final biggest = b.spans.fold<double>(b.spans.isEmpty ? defaultSize : 0, (m, s) => math.max(m, sizeOf(s)));
    final natural = biggest * docxLineNatural;
    final extra = b.lineHeightPt != null ? math.max(0.0, b.lineHeightPt! - natural) : math.max(0.0, (b.lineMultiple - 1) * natural);

    pw.TextStyle styleOf(RunSpan s) {
      final bold = s.bold || (heading != null && s.sizePt == null);
      final lines = [if (s.underline) pw.TextDecoration.underline, if (s.strike) pw.TextDecoration.lineThrough];
      return pw.TextStyle(
        font: fonts.pick(s.font, bold, s.italic, s.text),
        fontSize: sizeOf(s),
        color: s.color == null ? _black : PdfColor.fromInt(0xFF000000 | (s.color! & 0xFFFFFF)),
        decoration: lines.isEmpty ? null : pw.TextDecoration.combine(lines),
        lineSpacing: extra,
        fontFallback: fonts.fallback,
      );
    }

    final hang = b.listLabel == null ? 0.0 : math.max(18.0, -b.firstLinePt);
    final left = math.max(0.0, b.indentPt - hang);
    final room = math.max(40.0, width - left - hang - b.rightIndentPt);
    final content = <pw.Widget>[];
    final before = trimTop ? 0.0 : b.spaceBeforePt, after = trimBottom ? 0.0 : b.spaceAfterPt;
    final pictures = _pictures(b, room);
    pw.RichText? richText({required bool span}) => b.spans.isEmpty
        ? null
        : pw.RichText(
            textAlign: _textAlign(b.align),
            overflow: span ? pw.TextOverflow.span : null,
            text: pw.TextSpan(
              children: [
                if (b.listLabel == null && b.firstLinePt > 0) pw.WidgetSpan(child: pw.SizedBox(width: b.firstLinePt)),
                for (final s in b.spans) pw.TextSpan(text: s.text, style: styleOf(s)),
              ],
            ),
          );
    final plain =
        top && pictures == null && b.listLabel == null && left == 0 && b.rightIndentPt == 0 && b.spans.isNotEmpty && (b.align == 'left' || b.align == 'both');
    if (plain) return [if (before > 0) pw.SizedBox(height: before), richText(span: true)!, if (after > 0) pw.SizedBox(height: after)];
    final text = richText(span: false);
    // The text takes the whole line so that centred and right aligned words have room to move.
    if (text != null) content.add(pw.SizedBox(width: room, child: text));
    if (pictures != null) content.add(pictures);
    if (content.isEmpty) content.add(pw.SizedBox(height: natural * math.max(1, b.lineMultiple)));

    pw.Widget body = content.length == 1 ? content.first : pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: content);
    if (b.listLabel != null) {
      final label = b.spans.isEmpty ? pw.TextStyle(font: fonts.carlito(false, false), fontSize: defaultSize) : styleOf(b.spans.first);
      body = pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: hang,
            child: pw.Text(b.listLabel!, style: label.copyWith(decoration: pw.TextDecoration.none)),
          ),
          pw.Expanded(child: body),
        ],
      );
    }
    return [
      pw.Padding(
        padding: pw.EdgeInsets.only(left: left, right: b.rightIndentPt, top: before, bottom: after),
        child: body,
      ),
    ];
  }

  /// The pictures of a paragraph side by side, each made smaller when it would not fit the text or the page.
  pw.Widget? _pictures(ParaBlock b, double room) {
    final maxHeight = math.max(40.0, layout.heightPt - layout.top - layout.bottom - 8);
    final out = <pw.Widget>[];
    for (final pic in b.pictures) {
      final image = _image(pic.part);
      if (image == null || pic.widthPt <= 0 || pic.heightPt <= 0) continue;
      final k = math.min(1.0, math.min(room / pic.widthPt, maxHeight / pic.heightPt));
      out.add(pw.Image(image, width: pic.widthPt * k, height: pic.heightPt * k, fit: pw.BoxFit.fill));
    }
    if (out.isEmpty) return null;
    return pw.Wrap(
      alignment: switch (b.align) {
        'center' => pw.WrapAlignment.center,
        'right' => pw.WrapAlignment.end,
        _ => pw.WrapAlignment.start,
      },
      children: out,
    );
  }
}
