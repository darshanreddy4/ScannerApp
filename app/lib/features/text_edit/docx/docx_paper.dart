import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import 'docx_document.dart';
import 'docx_edit_cubit.dart';

/// Looks of a Word page: the page is drawn at the size it has on paper (in points), then scaled to the screen, so line breaks fall where
/// they do on a computer. Text is typed straight into the page.

/// Word's single line spacing is about this many times the size of the letters.
const docxLineNatural = 1.22;

const docxHeadingSizes = {0: 26.0, 1: 20.0, 2: 16.0, 3: 14.0};

/// A character that sits in front of the text of the paragraph being typed in, so Backspace at the start can be told from nothing happening.
const _sentinel = '\u200B';

/// The closest family this device has: Calibri (also the default of new files) is drawn with the look-alike that ships with the app.
String? docxPreviewFamily(String? font) {
  final f = (font ?? 'calibri').toLowerCase();
  if (f.contains('courier') || f.contains('consolas') || f.contains('mono')) return 'monospace';
  if (f.contains('sans')) return null;
  if (f.contains('times') || f.contains('cambria') || f.contains('georgia') || f.contains('garamond') || f.contains('serif')) return 'serif';
  if (f.contains('arial') || f.contains('helvetica') || f.contains('verdana') || f.contains('tahoma') || f.contains('trebuchet') || f.contains('segoe'))
    return null;
  return 'Carlito';
}

/// The look of one stretch of text of paragraph [b] when one point is [k] pixels.
TextStyle docxSpanStyle(ParaBlock b, RunSpan? span, double k) {
  final size = span?.sizePt ?? (docxHeadingSizes[b.headingLevel] ?? 11.0);
  final bold = (span?.bold ?? false) || (b.headingLevel != null && span?.sizePt == null);
  return TextStyle(
    fontSize: size * k,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    fontStyle: (span?.italic ?? false) ? FontStyle.italic : FontStyle.normal,
    color: span?.color == null ? const Color(0xFF000000) : Color(span!.color!),
    decoration: TextDecoration.combine([if (span?.underline ?? false) TextDecoration.underline, if (span?.strike ?? false) TextDecoration.lineThrough]),
    fontFamily: docxPreviewFamily(span?.font),
    height: b.lineHeightPt != null ? b.lineHeightPt! / size : b.lineMultiple * docxLineNatural,
    letterSpacing: 0,
  );
}

/// The pieces of text of a paragraph, each in its look. [text] is what is shown; when it differs from [modelText] (the words the looks were
/// read for) the looks follow the words that did not change, and new letters take the look of the letter before them.
List<InlineSpan> docxSpans({
  required ParaBlock block,
  required double k,
  required String text,
  required String modelText,
  List<(int, int, bool)> ranges = const [],
  TextRange? composing,
}) {
  if (text.isEmpty) return const [];
  final spans = block.spans;
  final starts = <int>[];
  var at = 0;
  for (final s in spans) {
    starts.add(at);
    at += s.text.length;
  }
  final modelLength = at;
  final same = text == modelText;
  var pre = 0, suf = 0;
  if (!same) {
    final limit = math.min(modelText.length, text.length);
    while (pre < limit && modelText.codeUnitAt(pre) == text.codeUnitAt(pre)) {
      pre++;
    }
    while (suf < limit - pre && modelText.codeUnitAt(modelText.length - 1 - suf) == text.codeUnitAt(text.length - 1 - suf)) {
      suf++;
    }
  }
  int oldIndex(int j) {
    if (same) return j;
    if (j < pre) return j;
    if (j >= text.length - suf) return j - (text.length - modelText.length);
    return math.max(0, pre - 1);
  }

  int spanAt(int o) {
    if (spans.isEmpty) return -1;
    final c = o.clamp(0, math.max(0, modelLength - 1));
    var lo = 0, hi = starts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (starts[mid] <= c) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  int keyAt(int j) {
    var hit = 0;
    if (same) {
      for (final r in ranges) {
        if (j >= r.$1 && j < r.$2) hit = r.$3 ? 2 : 1;
      }
    }
    final comp = composing != null && j >= composing.start && j < composing.end ? 1 : 0;
    return ((spanAt(oldIndex(j)) + 1) * 3 + hit) * 2 + comp;
  }

  final out = <InlineSpan>[];
  void flush(int from, int to, int key) {
    final comp = key % 2 == 1;
    final hit = (key ~/ 2) % 3;
    final idx = key ~/ 6 - 1;
    var style = docxSpanStyle(block, idx < 0 ? null : spans[idx], k);
    if (hit != 0) style = style.copyWith(backgroundColor: hit == 2 ? const Color(0x99FF6D00) : const Color(0x66FFC107));
    if (comp) style = style.copyWith(decoration: TextDecoration.combine([style.decoration ?? TextDecoration.none, TextDecoration.underline]));
    out.add(TextSpan(text: text.substring(from, to).replaceAll('\t', '\u2003'), style: style));
  }

  var from = 0;
  var current = keyAt(0);
  for (var j = 1; j < text.length; j++) {
    final key = keyAt(j);
    if (key != current) {
      flush(from, j, current);
      from = j;
      current = key;
    }
  }
  flush(from, text.length, current);
  return out;
}

/// The text of the paragraph being typed in. It shows each word in its Word look while the letters are typed, and tells the page when
/// Enter or Backspace-at-the-start is pressed.
class DocxTextController extends TextEditingController {
  DocxTextController({required this.block, required this.k, required this.modelText}) : super(text: _sentinel + modelText) {
    _prev = value;
    addListener(_onValue);
  }

  ParaBlock block;
  double k;

  /// The words the looks of [block] belong to.
  String modelText;
  List<(int, int, bool)> ranges = const [];
  void Function(int offset)? onEnter;
  VoidCallback? onBackspaceAtStart;

  late TextEditingValue _prev;
  var _busy = false;

  /// The words of the paragraph (without the hidden mark in front of them).
  String get content => text.startsWith(_sentinel) ? text.substring(1) : text;

  int get start => (selection.start - 1).clamp(0, content.length);
  int get end => (selection.end - 1).clamp(0, content.length);

  /// Puts new words in place, keeping the cursor where it was as far as the new text allows.
  void reset(String words) {
    _busy = true;
    final caret = (selection.isValid ? selection.baseOffset : 1).clamp(1, words.length + 1);
    value = TextEditingValue(
      text: _sentinel + words,
      selection: TextSelection.collapsed(offset: caret),
    );
    _prev = value;
    _busy = false;
    modelText = words;
  }

  void placeCaret(int offset) {
    _busy = true;
    value = value.copyWith(selection: TextSelection.collapsed(offset: (offset + 1).clamp(1, text.length)));
    _prev = value;
    _busy = false;
  }

  (int, int) _diff(String a, String b) {
    final limit = math.min(a.length, b.length);
    var pre = 0, suf = 0;
    while (pre < limit && a.codeUnitAt(pre) == b.codeUnitAt(pre)) {
      pre++;
    }
    while (suf < limit - pre && a.codeUnitAt(a.length - 1 - suf) == b.codeUnitAt(b.length - 1 - suf)) {
      suf++;
    }
    return (pre, suf);
  }

  void _onValue() {
    if (_busy) return;
    final v = value, prev = _prev;
    _prev = v;
    if (!v.text.startsWith(_sentinel)) {
      // The mark in front was deleted: Backspace at the start, or everything was replaced.
      final backspace = prev.text.startsWith(_sentinel) && v.text == prev.text.substring(1) && prev.selection.isCollapsed && prev.selection.baseOffset <= 1;
      _busy = true;
      final caret = (v.selection.baseOffset + 1).clamp(1, v.text.length + 1);
      value = TextEditingValue(
        text: _sentinel + v.text,
        selection: TextSelection.collapsed(offset: caret),
      );
      _prev = value;
      _busy = false;
      if (backspace) onBackspaceAtStart?.call();
      return;
    }
    if (v.selection.isValid && (v.selection.baseOffset < 1 || v.selection.extentOffset < 1)) {
      _busy = true;
      value = v.copyWith(
        selection: TextSelection(baseOffset: math.max(1, v.selection.baseOffset), extentOffset: math.max(1, v.selection.extentOffset)),
      );
      _prev = value;
      _busy = false;
      return;
    }
    if (v.text != prev.text && v.selection.isCollapsed) {
      final (pre, suf) = _diff(prev.text, v.text);
      final inserted = v.text.substring(pre, v.text.length - suf);
      final removed = prev.text.substring(pre, prev.text.length - suf);
      if (inserted == '\n' && removed.isEmpty) {
        _busy = true;
        value = TextEditingValue(
          text: v.text.replaceRange(pre, pre + 1, ''),
          selection: TextSelection.collapsed(offset: pre),
        );
        _prev = value;
        _busy = false;
        onEnter?.call(pre - 1);
      }
    }
  }

  @override
  void dispose() {
    removeListener(_onValue);
    super.dispose();
  }

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final words = content;
    final c = value.composing;
    final composing = withComposing && value.isComposingRangeValid && !c.isCollapsed ? TextRange(start: c.start - 1, end: c.end - 1) : null;
    return TextSpan(
      style: style,
      children: [
        TextSpan(text: _sentinel, style: docxSpanStyle(block, block.spans.firstOrNull, k)),
        ...docxSpans(block: block, k: k, text: words, modelText: modelText, ranges: ranges, composing: composing),
      ],
    );
  }
}

/// What the page is doing right now: which paragraph is typed in, which picture is chosen. The toolbar reads it.
class DocxPaperController extends ChangeNotifier {
  int? focused;
  int pendingOffset = 0;
  DocxTextController? text;
  ({int para, int ordinal})? picture;
  VoidCallback? _flushText;

  /// Puts the typed words into the document.
  void flush() => _flushText?.call();

  /// Starts typing in paragraph [index] with the cursor at [offset]. [commit] false skips putting the words typed so far into the
  /// document, for when the document was just changed in a way that makes them out of date.
  void focus(int index, {int offset = 0, bool commit = true}) {
    if (commit) {
      flush();
    } else {
      _flushText = null;
    }
    focused = index;
    pendingOffset = offset;
    picture = null;
    notifyListeners();
  }

  void blur() {
    flush();
    focused = null;
    picture = null;
    notifyListeners();
  }

  /// Stops typing or choosing without keeping anything, for when the paragraph or picture was just removed.
  void release() {
    _flushText = null;
    focused = null;
    picture = null;
    notifyListeners();
  }

  void selectPicture(int para, int ordinal) {
    flush();
    focused = null;
    picture = (para: para, ordinal: ordinal);
    notifyListeners();
  }

  void clearPicture() {
    if (picture == null) return;
    picture = null;
    notifyListeners();
  }

  void _attach(DocxTextController t, VoidCallback flush) {
    text = t;
    _flushText = flush;
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  void _detach(DocxTextController t) {
    if (!identical(text, t)) return;
    text = null;
    _flushText = null;
  }
}

/// The pages: paragraphs, tables and pictures, laid out at [scale] pixels per point and typed into directly.
class DocxPaper extends StatefulWidget {
  const DocxPaper({
    super.key,
    required this.blocks,
    required this.layout,
    this.headerLines = const [],
    this.footerLines = const [],
    required this.scale,
    required this.controller,
    required this.scroll,
    required this.viewportKey,
    required this.matches,
    required this.current,
    required this.imageBytes,
  });

  final List<DocBlock> blocks;

  /// Paper size, margins and border.
  final PageLayout layout;

  /// What every page shows at the top and at the bottom.
  final List<HfLine> headerLines;
  final List<HfLine> footerLines;

  /// Pixels per point.
  final double scale;
  final DocxPaperController controller;
  final ScrollController scroll;

  /// The box the page scrolls in, for scrolling while a picture is dragged to the top or bottom.
  final GlobalKey viewportKey;
  final List<DocMatch> matches;
  final int current;
  final Uint8List? Function(String part) imageBytes;

  @override
  State<DocxPaper> createState() => DocxPaperState();
}

class DocxPaperState extends State<DocxPaper> {
  final _keys = <int, GlobalKey>{};
  final _images = <String, Uint8List?>{};
  final dropAfter = ValueNotifier<int?>(null);
  Timer? _autoScroll;
  Offset? _dragPoint;
  final _tableKeys = <int, GlobalKey>{};

  /// Space put before a block so that it starts on the next page, by the number of the block.
  final _gaps = <int, double>{};
  var _pages = 1;
  var _measuring = false;

  GlobalKey keyFor(int index) => _keys.putIfAbsent(index, GlobalKey.new);

  Uint8List? bytesOf(String part) => _images.putIfAbsent(part, () => widget.imageBytes(part));

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(DocxPaper old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _autoScroll?.cancel();
    dropAfter.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  // A header or footer taller than its margin pushes the text away from it, as in Word.
  double get _topPt => widget.headerLines.isEmpty
      ? widget.layout.top
      : math.max(widget.layout.top, widget.layout.headerPt + widget.headerLines.length * 11 * docxLineNatural + 4);
  double get _bottomPt => widget.footerLines.isEmpty
      ? widget.layout.bottom
      : math.max(widget.layout.bottom, widget.layout.footerPt + widget.footerLines.length * 11 * docxLineNatural + 4);

  /// Works out where one page ends and the next begins: a block that would cross the bottom margin moves to the top of the next page,
  /// and a page break starts a new one. The words cannot be split across pages, so a block taller than a page just runs on.
  void _paginate() {
    _measuring = false;
    if (!mounted) return;
    final k = widget.scale, l = widget.layout;
    final pageH = l.heightPt * k, topK = _topPt * k, bottomK = _bottomPt * k;
    final stride = pageH + kPageGap;
    final contentH = pageH - topK - bottomK;
    var at = topK;
    var forceNext = false;
    final gaps = <int, double>{};
    final blocks = widget.blocks;
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      final box = (b is ParaBlock ? _keys[b.index] : _tableKeys[i])?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final h = box.size.height;
      final page = (at / stride).floor();
      final pageTop = page * stride + topK, limit = page * stride + pageH - bottomK;
      final forced = forceNext || (b is ParaBlock && b.pageBreakBefore);
      forceNext = false;
      if (at > pageTop + 0.5 && (forced || (at + h > limit + 0.5 && h <= contentH))) {
        final next = (page + 1) * stride + topK;
        gaps[i] = next - at;
        at = next;
      }
      at += h;
      if (b is ParaBlock && b.pageBreakAfter) forceNext = true;
    }
    final pages = math.max(1, ((at + bottomK) / stride).ceil());
    var changed = pages != _pages || gaps.length != _gaps.length;
    for (final e in gaps.entries) {
      if (((_gaps[e.key] ?? -1) - e.value).abs() > 0.5) changed = true;
    }
    if (!changed) return;
    setState(() {
      _pages = pages;
      _gaps
        ..clear()
        ..addAll(gaps);
    });
  }

  /// Scrolls so that paragraph [index] is in view.
  void scrollTo(int index) {
    final ctx = _keys[index]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3, duration: const Duration(milliseconds: 250));
  }

  // ------------------------------------------------------------------ dragging a picture

  void beginPictureDrag() {
    widget.controller.flush();
    _autoScroll?.cancel();
    _autoScroll = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
  }

  void dragTo(Offset global) {
    _dragPoint = global;
    dropAfter.value = _targetFor(global);
  }

  void _tick() {
    final p = _dragPoint;
    final box = widget.viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (p == null || box == null || !box.attached || !widget.scroll.hasClients) return;
    final top = box.localToGlobal(Offset.zero).dy, bottom = top + box.size.height;
    final pos = widget.scroll.position;
    var next = pos.pixels;
    if (p.dy < top + 90) next -= 12;
    if (p.dy > bottom - 90) next += 12;
    next = next.clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if (next != pos.pixels) {
      widget.scroll.jumpTo(next);
      dropAfter.value = _targetFor(p);
    }
  }

  /// The paragraph a picture dropped at [global] goes after: -1 for the top of the document.
  int? _targetFor(Offset global) {
    final indices = _keys.keys.toList()..sort();
    int? last;
    for (final i in indices) {
      final box = _keys[i]!.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final top = box.localToGlobal(Offset.zero).dy, height = box.size.height;
      last = i;
      if (global.dy < top + height) return global.dy < top + height / 2 ? i - 1 : i;
    }
    return last;
  }

  void endPictureDrag(int para, int ordinal) {
    _autoScroll?.cancel();
    _autoScroll = null;
    final target = dropAfter.value;
    dropAfter.value = null;
    _dragPoint = null;
    if (target == null || !mounted) return;
    final moved = context.read<DocxEditCubit>().movePicture(para, ordinal, target);
    if (moved != null) widget.controller.selectPicture(moved, 0);
  }

  // ------------------------------------------------------------------ building

  @override
  Widget build(BuildContext context) {
    final ranges = <int, List<(int, int, bool)>>{};
    for (var i = 0; i < widget.matches.length; i++) {
      final m = widget.matches[i];
      ranges.putIfAbsent(m.paragraph, () => []).add((m.start, m.end, i == widget.current));
    }
    final l = widget.layout, k = widget.scale;
    if (!_measuring) {
      _measuring = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _paginate());
    }
    final stride = l.heightPt * k + kPageGap;
    return CustomPaint(
      painter: DocxSheetsPainter(layout: l, k: k, pages: _pages, header: widget.headerLines, footer: widget.footerLines),
      // A tap on the blank part of a page (margins, below the last line, an empty page) starts typing, as in a word processor.
      child: GestureDetector(
        key: const ValueKey('docx-blank-tap'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _tapBlank(d.globalPosition),
        child: Padding(
          padding: EdgeInsets.fromLTRB(l.left * k, _topPt * k, l.right * k, 0),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: _pages * stride - kPageGap - _topPt * k),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _blocks(widget.blocks, ranges, top: true)),
          ),
        ),
      ),
    );
  }

  /// Puts the cursor where a tap on the empty part of the page would expect it: at the end of the text when the tap is below it, at
  /// the start when above, and a new line below a picture that ends the document.
  void _tapBlank(Offset global) {
    final c = widget.controller;
    c.clearPicture();
    ParaBlock? last, nearest;
    var nearestGap = double.infinity, nearestTop = 0.0, nearestBottom = 0.0, lastBottom = 0.0;
    for (final b in widget.blocks) {
      if (b is! ParaBlock) continue;
      final box = _keys[b.index]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy, bottom = top + box.size.height;
      last = b;
      lastBottom = bottom;
      final gap = global.dy < top ? top - global.dy : (global.dy > bottom ? global.dy - bottom : 0.0);
      if (gap < nearestGap) {
        nearestGap = gap;
        nearest = b;
        nearestTop = top;
        nearestBottom = bottom;
      }
    }
    if (nearest == null || last == null) return;
    // Below the last paragraph: a picture there needs a new line under it, text is simply continued.
    if (global.dy > lastBottom && last.pictures.isNotEmpty) {
      c.flush();
      c.focus(context.read<DocxEditCubit>().addAfter(last.index), commit: false);
      return;
    }
    if (nearest.text.isEmpty && nearest.pictures.isNotEmpty) return;
    final end = nearest.text.length;
    final side = (context.findRenderObject() as RenderBox?)?.globalToLocal(global).dx ?? 0;
    final half = (context.size?.width ?? 0) / 2;
    final offset = global.dy < nearestTop ? 0 : (global.dy > nearestBottom ? end : (side < half ? 0 : end));
    c.focus(nearest.index, offset: offset);
  }

  List<Widget> _blocks(List<DocBlock> blocks, Map<int, List<(int, int, bool)>> ranges, {bool top = false}) {
    final k = widget.scale;
    final out = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      final gap = top ? _gaps[i] ?? 0 : 0.0;
      if (gap > 0) out.add(SizedBox(height: gap));
      switch (b) {
        case ParaBlock():
          final prev = i > 0 && blocks[i - 1] is ParaBlock ? blocks[i - 1] as ParaBlock : null;
          final next = i + 1 < blocks.length && blocks[i + 1] is ParaBlock ? blocks[i + 1] as ParaBlock : null;
          bool joined(ParaBlock? o) => b.contextual && o != null && o.contextual && o.styleId == b.styleId;
          out.add(
            _Para(
              key: ValueKey('docx-para-${b.index}'),
              block: b,
              k: k,
              paper: this,
              ranges: ranges[b.index] ?? const [],
              trimTop: joined(prev),
              trimBottom: joined(next),
            ),
          );
        case TableBlock():
          final columns = b.rows.fold<int>(1, (m, r) => r.length > m ? r.length : m);
          out.add(
            KeyedSubtree(
              key: top ? _tableKeys.putIfAbsent(i, GlobalKey.new) : null,
              child: Padding(
                padding: EdgeInsetsDirectional.only(top: b.bordered ? 4 * k : 0, bottom: b.bordered ? 4 * k : 0, start: b.indentPt * k),
                child: Table(
                  columnWidths: b.columnWidthsPt.isEmpty
                      ? null
                      : {for (var i = 0; i < b.columnWidthsPt.length; i++) i: FixedColumnWidth(b.columnWidthsPt[i] * k)},
                  border: b.bordered ? TableBorder.all(color: const Color(0xFF7F7F7F), width: math.max(0.5, 0.5 * k)) : null,
                  defaultVerticalAlignment: TableCellVerticalAlignment.top,
                  children: [
                    for (final row in b.rows)
                      TableRow(
                        children: [
                          for (var c = 0; c < columns; c++)
                            c < row.length
                                ? Padding(
                                    padding: EdgeInsets.symmetric(horizontal: b.bordered ? 5.4 * k : 0),
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _blocks(row[c], ranges)),
                                  )
                                : const SizedBox.shrink(),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
      }
    }
    return out;
  }
}

/// The distance between two pages, in pixels.
const kPageGap = 14.0;

/// Draws a white sheet with a shadow for each page, and the page border on it.
class DocxSheetsPainter extends CustomPainter {
  DocxSheetsPainter({required this.layout, required this.k, required this.pages, this.header = const [], this.footer = const []});
  final PageLayout layout;
  final double k;
  final int pages;
  final List<HfLine> header;
  final List<HfLine> footer;

  @override
  void paint(Canvas canvas, Size size) {
    final pageH = layout.heightPt * k, w = size.width, stride = pageH + kPageGap;
    final shadow = Paint()
      ..color = const Color(0x24000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final white = Paint()..color = Colors.white;
    for (var n = 0; n < pages; n++) {
      final rect = Rect.fromLTWH(0, n * stride, w, pageH);
      canvas.drawRect(rect.shift(const Offset(0, 1)), shadow);
      canvas.drawRect(rect, white);
      final border = layout.border;
      if (border != null) _border(canvas, rect, border);
      _lines(canvas, rect, header, n + 1, atTop: true);
      _lines(canvas, rect, footer, n + 1, atTop: false);
    }
  }

  /// Draws the header at the top of a page, or the footer at the bottom, inside the side margins.
  void _lines(Canvas canvas, Rect page, List<HfLine> lines, int number, {required bool atTop}) {
    if (lines.isEmpty) return;
    final width = page.width - (layout.left + layout.right) * k;
    if (width <= 0) return;
    final painters = <TextPainter>[];
    for (final line in lines) {
      final align = switch (line.align) {
        'center' => TextAlign.center,
        'right' => TextAlign.right,
        _ => TextAlign.left,
      };
      painters.add(
        TextPainter(
          text: TextSpan(
            text: line.textFor(number, pages),
            style: TextStyle(fontFamily: 'Carlito', fontSize: 11 * k, height: 1.22, color: const Color(0xFF000000)),
          ),
          textAlign: align,
          textDirection: TextDirection.ltr,
        )..layout(minWidth: width, maxWidth: width),
      );
    }
    final total = painters.fold<double>(0, (sum, p) => sum + p.height);
    var y = atTop ? page.top + layout.headerPt * k : page.bottom - layout.footerPt * k - total;
    for (final painter in painters) {
      painter.paint(canvas, Offset(page.left + layout.left * k, y));
      y += painter.height;
      painter.dispose();
    }
  }

  void _border(Canvas canvas, Rect page, PageBorder b) {
    final paint = Paint()
      ..color = Color(0xFF000000 | b.color)
      ..strokeWidth = math.max(0.6, b.widthPt * k)
      ..style = PaintingStyle.stroke;
    final space = b.spacePt * k;
    // Measured from the page edge, or from the text (outwards from the margin).
    final left = b.fromText ? page.left + layout.left * k - space : page.left + space;
    final right = b.fromText ? page.right - layout.right * k + space : page.right - space;
    final top = b.fromText ? page.top + layout.top * k - space : page.top + space;
    final bottom = b.fromText ? page.bottom - layout.bottom * k + space : page.bottom - space;
    void line(Offset a, Offset c, {double shift = 0}) {
      final horizontal = a.dy == c.dy;
      final off = horizontal ? Offset(0, shift) : Offset(shift, 0);
      _stroke(canvas, a + off, c + off, paint, b.style);
    }

    final gap = paint.strokeWidth * 2;
    for (final side in b.sides) {
      final (a, c) = switch (side) {
        'top' => (Offset(left, top), Offset(right, top)),
        'bottom' => (Offset(left, bottom), Offset(right, bottom)),
        'left' => (Offset(left, top), Offset(left, bottom)),
        _ => (Offset(right, top), Offset(right, bottom)),
      };
      if (b.style == 'double') {
        line(a, c, shift: -gap / 2);
        line(a, c, shift: gap / 2);
      } else {
        line(a, c);
      }
    }
  }

  void _stroke(Canvas canvas, Offset a, Offset c, Paint paint, String style) {
    if (style != 'dashed' && style != 'dotted') {
      canvas.drawLine(a, c, paint);
      return;
    }
    final dash = paint.strokeWidth * (style == 'dashed' ? 4 : 1.2), gap = paint.strokeWidth * (style == 'dashed' ? 3 : 2.2);
    final total = (c - a).distance;
    final dir = (c - a) / total;
    for (var d = 0.0; d < total; d += dash + gap) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + dash, total), paint);
    }
  }

  @override
  bool shouldRepaint(DocxSheetsPainter old) => true;
}

class _Para extends StatefulWidget {
  const _Para({super.key, required this.block, required this.k, required this.paper, required this.ranges, required this.trimTop, required this.trimBottom});
  final ParaBlock block;
  final double k;
  final DocxPaperState paper;
  final List<(int, int, bool)> ranges;
  final bool trimTop;
  final bool trimBottom;

  @override
  State<_Para> createState() => _ParaState();
}

class _ParaState extends State<_Para> {
  DocxTextController? _text;
  final _focus = FocusNode();
  Timer? _debounce;

  DocxPaperController get _paper => widget.paper.widget.controller;
  bool get _editing => _paper.focused == widget.block.index;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Para old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final t = _text;
    if (t != null) {
      _paper._detach(t);
      t.dispose();
    }
    _focus.dispose();
    super.dispose();
  }

  void _sync() {
    final editing = _editing;
    if (editing && _text == null) {
      _start();
    } else if (!editing && _text != null) {
      _stop();
    } else if (editing) {
      _refresh();
    }
  }

  void _start() {
    final b = widget.block;
    final t = DocxTextController(block: b, k: widget.k, modelText: b.text)
      ..ranges = widget.ranges
      ..onEnter = _enter
      ..onBackspaceAtStart = _backspace;
    t.placeCaret(_paper.pendingOffset.clamp(0, b.text.length));
    t.addListener(_typed);
    _text = t;
    _paper._attach(t, _flush);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _text != null) _focus.requestFocus();
    });
  }

  void _stop() {
    _debounce?.cancel();
    final t = _text!;
    _text = null;
    _paper._detach(t);
    WidgetsBinding.instance.addPostFrameCallback((_) => t.dispose());
  }

  /// A change made to the document from outside (undo, replace, a look) puts its words into the box; words typed and not yet kept stay.
  void _refresh() {
    final t = _text!, b = widget.block;
    t.block = b;
    t.k = widget.k;
    t.ranges = widget.ranges;
    if (b.text == t.content) {
      t.modelText = b.text;
    } else if (b.text != t.modelText) {
      t.reset(b.text);
    }
  }

  void _typed() {
    final t = _text;
    if (t == null) return;
    _debounce?.cancel();
    if (t.content != widget.block.text) _debounce = Timer(const Duration(milliseconds: 700), _flush);
  }

  void _flush() {
    _debounce?.cancel();
    final t = _text;
    if (t == null || !mounted) return;
    context.read<DocxEditCubit>().commitText(widget.block.index, t.content);
  }

  void _enter(int offset) {
    final t = _text;
    if (t == null) return;
    _debounce?.cancel();
    final cubit = context.read<DocxEditCubit>();
    final index = widget.block.index;
    cubit.commitText(index, t.content);
    final created = cubit.pressEnter(index, offset);
    _paper.focus(created, offset: 0, commit: false);
  }

  void _backspace() {
    final t = _text;
    if (t == null) return;
    _debounce?.cancel();
    final cubit = context.read<DocxEditCubit>();
    final index = widget.block.index;
    cubit.commitText(index, t.content);
    final at = cubit.backspaceAtStart(index);
    if (at != null) _paper.focus(at.index, offset: at.offset, commit: false);
  }

  TextAlign get _align => switch (widget.block.align) {
    'center' => TextAlign.center,
    'right' => TextAlign.end,
    'both' => TextAlign.justify,
    _ => TextAlign.start,
  };

  Widget _field(TextStyle base) => TextField(
    key: const ValueKey('docx-paragraph-field'),
    controller: _text,
    focusNode: _focus,
    style: base,
    textAlign: _align,
    maxLines: null,
    keyboardType: TextInputType.multiline,
    textInputAction: TextInputAction.newline,
    textCapitalization: TextCapitalization.sentences,
    cursorColor: AppColors.primary,
    cursorWidth: math.max(1, widget.k * 0.9),
    decoration: const InputDecoration.collapsed(hintText: null),
    scrollPadding: const EdgeInsets.all(120),
  );

  Widget _display(TextStyle base) {
    final b = widget.block;
    final spans = docxSpans(block: b, k: widget.k, text: b.text, modelText: b.text, ranges: widget.ranges);
    final span = TextSpan(
      style: base,
      children: spans.isEmpty ? [TextSpan(text: _sentinel, style: base)] : spans,
    );
    return LayoutBuilder(
      builder: (context, c) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final painter = TextPainter(text: span, textAlign: _align, textDirection: Directionality.of(context))..layout(maxWidth: c.maxWidth);
          final offset = painter.getPositionForOffset(d.localPosition).offset;
          painter.dispose();
          _paper.focus(b.index, offset: offset.clamp(0, b.text.length));
        },
        child: RichText(text: span, textAlign: _align),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    final k = widget.k;
    final base = docxSpanStyle(b, b.spans.firstOrNull, k);
    final editing = _text != null;
    final pictureOnly = b.text.isEmpty && b.pictures.isNotEmpty && !editing;
    final labelWidth = b.listLabel == null ? 0.0 : math.max(18.0, -b.firstLinePt) * k;
    final left = math.max(0.0, b.indentPt * k - labelWidth);
    final content = Padding(
      padding: EdgeInsetsDirectional.only(
        start: left,
        end: b.rightIndentPt * k,
        top: widget.trimTop ? 0 : b.spaceBeforePt * k,
        bottom: widget.trimBottom ? 0 : b.spaceAfterPt * k,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!pictureOnly)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (b.listLabel != null)
                  SizedBox(
                    width: labelWidth,
                    child: RichText(
                      text: TextSpan(
                        text: b.listLabel,
                        style: base.copyWith(fontWeight: FontWeight.w400),
                      ),
                    ),
                  ),
                Expanded(child: editing ? _field(base) : _display(base)),
              ],
            ),
          if (b.pictures.length > 1)
            // Several pictures in one paragraph stand next to each other and wrap to the next line when the row is full, as in Word.
            Wrap(
              alignment: switch (b.align) {
                'center' => WrapAlignment.center,
                'right' => WrapAlignment.end,
                _ => WrapAlignment.start,
              },
              spacing: 4 * k,
              runSpacing: 4 * k,
              children: [
                for (var i = 0; i < b.pictures.length; i++)
                  _PictureView(
                    key: ValueKey('docx-pic-${b.index}-$i'),
                    paper: widget.paper,
                    para: b.index,
                    ordinal: i,
                    pic: b.pictures[i],
                    k: k,
                    align: Alignment.centerLeft,
                    inline: true,
                  ),
              ],
            )
          else
            for (var i = 0; i < b.pictures.length; i++)
              _PictureView(
                key: ValueKey('docx-pic-${b.index}-$i'),
                paper: widget.paper,
                para: b.index,
                ordinal: i,
                pic: b.pictures[i],
                k: k,
                align: switch (b.align) {
                  'center' => Alignment.center,
                  'right' => Alignment.centerRight,
                  _ => Alignment.centerLeft,
                },
              ),
        ],
      ),
    );
    return KeyedSubtree(
      key: widget.paper.keyFor(b.index),
      child: Stack(
        children: [
          content,
          ValueListenableBuilder<int?>(
            valueListenable: widget.paper.dropAfter,
            builder: (_, target, _) => target == null
                ? const SizedBox.shrink()
                : Positioned.fill(
                    child: IgnorePointer(child: Stack(children: [if (target == -1 && b.index == 0) _bar(top: true), if (target == b.index) _bar(top: false)])),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _bar({required bool top}) => Positioned(
    left: 0,
    right: 0,
    top: top ? 0 : null,
    bottom: top ? null : 0,
    child: Container(height: 3, color: AppColors.primary),
  );
}

class _PictureView extends StatefulWidget {
  const _PictureView({
    super.key,
    required this.paper,
    required this.para,
    required this.ordinal,
    required this.pic,
    required this.k,
    required this.align,
    this.inline = false,
  });
  final DocxPaperState paper;
  final int para;
  final int ordinal;
  final PicBlock pic;
  final double k;
  final Alignment align;

  /// The picture is one of several in a row and takes only the room it needs.
  final bool inline;

  @override
  State<_PictureView> createState() => _PictureViewState();
}

class _PictureViewState extends State<_PictureView> {
  double? _live;

  @override
  Widget build(BuildContext context) {
    final bytes = widget.paper.bytesOf(widget.pic.part);
    if (bytes == null) return const SizedBox.shrink();
    final controller = widget.paper.widget.controller;
    final selected = controller.picture?.para == widget.para && controller.picture?.ordinal == widget.ordinal;
    return LayoutBuilder(
      builder: (context, c) {
        final width = (_live ?? widget.pic.widthPt * widget.k).clamp(10.0, math.max(10.0, c.maxWidth)).toDouble();
        final height = width * widget.pic.heightPt / widget.pic.widthPt;
        Widget image() => SizedBox(
          width: width,
          height: height,
          child: Image.memory(
            bytes,
            fit: BoxFit.fill,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFE0E0E0)),
          ),
        );
        final body = Stack(
          children: [
            image(),
            if (selected)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(border: Border.all(color: AppColors.primary, width: 2)),
                  ),
                ),
              ),
            if (selected)
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  key: const ValueKey('docx-pic-handle'),
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => setState(() => _live = ((_live ?? width) + d.delta.dx).clamp(20.0, c.maxWidth)),
                  onPanEnd: (_) {
                    final w = _live;
                    setState(() => _live = null);
                    if (w != null) context.read<DocxEditCubit>().resizePicture(widget.para, widget.ordinal, w / widget.k);
                  },
                  child: Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.bottomRight,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
        final drag = LongPressDraggable<({int para, int ordinal})>(
          key: ValueKey('docx-pic-drag-${widget.para}-${widget.ordinal}'),
          data: (para: widget.para, ordinal: widget.ordinal),
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: Opacity(
            opacity: 0.8,
            child: SizedBox(
              width: math.min(width, 200),
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: image()),
          onDragStarted: () {
            controller.selectPicture(widget.para, widget.ordinal);
            widget.paper.beginPictureDrag();
          },
          onDragUpdate: (d) => widget.paper.dragTo(d.globalPosition),
          onDragEnd: (_) => widget.paper.endPictureDrag(widget.para, widget.ordinal),
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => controller.selectPicture(widget.para, widget.ordinal), child: body),
        );
        return widget.inline ? drag : Align(alignment: widget.align, child: drag);
      },
    );
  }
}
