import 'dart:math' as math;
import 'dart:typed_data';

import '../../reader/data/pdf_text_edit.dart';
import 'pdf_rows.dart';
import '../sheets/data/csv.dart';
import '../sheets/data/xlsx_writer.dart';

// ------------------------------------------------------------------ to Excel

/// A table found in a PDF: [rows] of cells, on pages [firstPage] to [lastPage] (from 0); [top] and [bottom] are shares of the page.
class PdfTable {
  PdfTable(this.firstPage, this.top, this.bottom, this.rows) : lastPage = firstPage;

  final int firstPage;
  int lastPage;
  final double top;
  double bottom;
  final List<List<String>> rows;

  int get columns => rows.first.length;
}

PdfTable? _tableOf(List<PdfRow> block, int page) {
  // The columns come from the rows under the first one: a heading is often centred over its column and does not line up with the cells.
  final spans = [
    for (final row in block.skip(block.length > 1 ? 1 : 0))
      for (final c in row.cells) (c.box.left, c.box.right),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  // Cells whose sides overlap belong to the same column, whatever their alignment.
  final columns = <(double, double)>[];
  for (final s in spans) {
    if (columns.isNotEmpty && s.$1 <= columns.last.$2 + 0.004) {
      columns[columns.length - 1] = (columns.last.$1, math.max(columns.last.$2, s.$2));
    } else {
      columns.add(s);
    }
  }
  if (columns.length < 2) return null;
  final grid = <List<String>>[];
  for (final row in block) {
    final cells = List.filled(columns.length, '');
    for (final c in row.cells) {
      // The column it overlaps most, or else the nearest one.
      var at = 0;
      var best = -double.infinity;
      for (var k = 0; k < columns.length; k++) {
        final overlap = math.min(c.box.right, columns[k].$2) - math.max(c.box.left, columns[k].$1);
        if (overlap > best) {
          best = overlap;
          at = k;
        }
      }
      cells[at] = cells[at].isEmpty ? c.text : '${cells[at]} ${c.text}';
    }
    grid.add(cells);
  }
  final used = [
    for (var c = 0; c < columns.length; c++)
      if (grid.any((r) => r[c].isNotEmpty)) c,
  ];
  final rows = [
    for (final r in grid) [for (final c in used) r[c]],
  ];
  // Something is a table when at least two rows have two cells and two columns hold more than one cell.
  final wide = rows.where((r) => r.where((c) => c.isNotEmpty).length >= 2).length;
  final deep = [for (var c = 0; c < used.length; c++) rows.where((r) => r[c].isNotEmpty).length].where((n) => n >= 2).length;
  if (used.length < 2 || wide < 2 || deep < 2) return null;
  return PdfTable(page, block.first.top, block.last.bottom, rows);
}

/// The tables of a PDF, in reading order. A table that goes on over the page break is one table.
List<PdfTable> findPdfTables(Uint8List pdf, {int maxPages = 200}) {
  final pages = analyzePdfForEditing(pdf, maxPages: maxPages, gapFactor: 0.8);
  final found = <PdfTable>[];
  for (var n = 0; n < pages.length; n++) {
    final rows = rowsOfLines(pages[n].lines, pages[n].widthPt / pages[n].aspect);
    final heightPt = pages[n].widthPt / pages[n].aspect;
    var i = 0;
    while (i < rows.length) {
      if (rows[i].cells.length < 2) {
        i++;
        continue;
      }
      final block = <PdfRow>[];
      var j = i;
      while (j < rows.length) {
        final row = rows[j];
        final tabular = row.cells.length >= 2;
        // A line with one piece between two rows of cells is a cell that is wider than the others.
        final between = !tabular && block.isNotEmpty && j + 1 < rows.length && rows[j + 1].cells.length >= 2;
        if (!tabular && !between) break;
        if (block.isNotEmpty && (row.top - block.last.bottom) * heightPt > 2.5 * row.fontSize) break;
        block.add(row);
        j++;
      }
      final table = _tableOf(block, n);
      if (table != null) found.add(table);
      i = math.max(j, i + 1);
    }
  }
  final out = <PdfTable>[];
  for (final t in found) {
    final prev = out.isEmpty ? null : out.last;
    if (prev != null && t.firstPage == prev.lastPage + 1 && t.columns == prev.columns && prev.bottom > 0.7 && t.top < 0.3) {
      final repeated = t.rows.first.join('|') == prev.rows.first.join('|');
      prev.rows.addAll(t.rows.skip(repeated ? 1 : 0));
      prev.lastPage = t.firstPage;
      prev.bottom = t.bottom;
      continue;
    }
    out.add(t);
  }
  return out;
}

/// The tables of a PDF as an Excel workbook with a sheet for each. Returns null when there is none.
Uint8List? pdfToXlsxBytes(Uint8List pdf, {int maxTables = 50}) {
  final tables = findPdfTables(pdf).take(maxTables).toList();
  if (tables.isEmpty) return null;
  return writeXlsx(workbookFromTables([for (var i = 0; i < tables.length; i++) (name: 'Table ${i + 1}', rows: tables[i].rows)]));
}
