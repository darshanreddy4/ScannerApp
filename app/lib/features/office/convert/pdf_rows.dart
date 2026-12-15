import 'dart:math' as math;

import '../../reader/data/pdf_text_edit.dart';

/// A visual row of a page: the pieces of text that sit on the same line, from left to right. Positions are shares of the page.
class PdfRow {
  PdfRow(PdfLine first) : cells = [first];

  final List<PdfLine> cells;

  double get top => cells.map((c) => c.box.top).reduce(math.min);
  double get bottom => cells.map((c) => c.box.bottom).reduce(math.max);
  double get left => cells.first.box.left;
  double get right => cells.map((c) => c.box.right).reduce(math.max);
  double get centerY => cells.map((c) => c.box.centerY).reduce((a, b) => a + b) / cells.length;

  /// The piece with the most letters speaks for the row.
  PdfLine get main => cells.reduce((a, b) => b.text.length > a.text.length ? b : a);
  double get fontSize => main.fontSize;
}

/// Groups lines that sit at the same height into rows, from the top of the page down. [heightPt] is the page height in points.
List<PdfRow> rowsOfLines(List<PdfLine> input, double heightPt) {
  final lines = [...input]..sort((a, b) => a.box.centerY.compareTo(b.box.centerY));
  final rows = <PdfRow>[];
  for (final line in lines) {
    final row = rows.isEmpty ? null : rows.last;
    if (row != null && (line.box.centerY - row.centerY).abs() * heightPt <= 0.45 * math.max(line.fontSize, row.fontSize)) {
      row.cells.add(line);
    } else {
      rows.add(PdfRow(line));
    }
  }
  for (final row in rows) {
    row.cells.sort((a, b) => a.box.left.compareTo(b.box.left));
  }
  return rows;
}
