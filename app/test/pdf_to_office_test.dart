import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;

import 'package:doculoom/features/office/convert/pdf_to_docx.dart';
import 'package:doculoom/features/office/convert/pdf_to_office.dart';
import 'package:doculoom/features/office/sheets/data/xlsx_reader.dart';
import 'package:doculoom/features/office/sheets/domain/sheet_model.dart';
import 'package:doculoom/features/text_edit/docx/docx_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

Future<Uint8List> _pdf(List<pw.Widget> Function() body) async {
  final regular = pw.Font.ttf(ByteData.sublistView(File('assets/fonts/Roboto-Regular.ttf').readAsBytesSync()));
  final bold = pw.Font.ttf(ByteData.sublistView(File('assets/fonts/Roboto-Bold.ttf').readAsBytesSync()));
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );
  doc.addPage(pw.MultiPage(build: (_) => body()));
  return doc.save();
}

String _cell(Sheet s, int row, int col) {
  final v = s.cells[CellRef.key(row, col)]?.value;
  return switch (v) {
    NumberValue() => '${v.number}',
    TextValue() => v.text,
    _ => '',
  };
}

void main() {
  final paragraph =
      'This is a long paragraph of plain text that is written so that it needs more than one line on the page, because the lines of one paragraph '
      'have to be joined again when the PDF is turned into a Word document, and the words must not be lost on the way.';

  String xmlOf(Uint8List docx) => utf8.decode(ZipDecoder().decodeBytes(docx).findFile('word/document.xml')!.content as List<int>);

  List<String> paragraphTexts(DocxDocument doc) => [
    for (final b in doc.view())
      if (b is ParaBlock && b.text.isNotEmpty) b.text,
  ];

  test('a Word file made of a PDF keeps its page size, fonts, sizes, indents and the space between paragraphs', () async {
    final pdf = await _pdf(
      () => [
        pw.Text('Annual Report', style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 40),
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 60),
          child: pw.Text('An indented line', style: const pw.TextStyle(fontSize: 11)),
        ),
        pw.SizedBox(height: 10),
        pw.Text(paragraph, style: const pw.TextStyle(fontSize: 11)),
      ],
    );
    final bytes = pdfToDocxBytes(pdf)!;
    final xml = xmlOf(bytes);
    expect(xml, contains('<w:pgSz w:w="11906" w:h="16838"/>'), reason: 'the page is as big as the PDF page (A4)');
    expect(xml, contains('<w:sz w:val="52"/>'), reason: 'the title keeps its 26 pt');
    expect(xml, contains('<w:b/>'));
    final doc = DocxDocument.open(bytes);
    final texts = paragraphTexts(doc);
    expect(texts.first, 'Annual Report');
    final indented = doc.view().whereType<ParaBlock>().firstWhere((b) => b.text == 'An indented line');
    final plain = doc.view().whereType<ParaBlock>().firstWhere((b) => b.text.startsWith('This is a long'));
    expect(indented.indentPt - plain.indentPt, closeTo(60, 3), reason: 'the indent of the PDF');
    expect(plain.spaceBeforePt, greaterThan(5), reason: 'the gap before the paragraph is kept');
    expect(plain.text, contains('lost on the way.'), reason: 'every line of the paragraph is there');
  });

  test('centred and right aligned lines keep their alignment', () async {
    final pdf = await _pdf(
      () => [
        pw.Text(paragraph, style: const pw.TextStyle(fontSize: 11)),
        pw.SizedBox(height: 20),
        pw.Center(child: pw.Text('Centred title', style: const pw.TextStyle(fontSize: 16))),
        pw.SizedBox(height: 20),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Right side line', style: const pw.TextStyle(fontSize: 11)),
        ),
      ],
    );
    final doc = DocxDocument.open(pdfToDocxBytes(pdf)!);
    String alignOf(String text) => doc.view().whereType<ParaBlock>().firstWhere((b) => b.text == text).align;
    expect(alignOf('Centred title'), 'center');
    expect(alignOf('Right side line'), 'right');
  });

  test('a pictures stays in its place and in the file', () async {
    final photo = img.Image(width: 40, height: 30)..clear(img.ColorRgb8(200, 30, 30));
    final pdf = await _pdf(
      () => [
        pw.Text('Before the picture', style: const pw.TextStyle(fontSize: 11)),
        pw.SizedBox(height: 20),
        pw.Image(pw.MemoryImage(Uint8List.fromList(img.encodePng(photo))), width: 120, height: 90),
        pw.SizedBox(height: 20),
        pw.Text('After the picture', style: const pw.TextStyle(fontSize: 11)),
      ],
    );
    final bytes = pdfToDocxBytes(pdf)!;
    final archive = ZipDecoder().decodeBytes(bytes);
    expect(archive.files.where((f) => f.name.startsWith('word/media/')), hasLength(1));
    final doc = DocxDocument.open(bytes);
    final blocks = doc.view().whereType<ParaBlock>().toList();
    final at = blocks.indexWhere((b) => b.pictures.isNotEmpty);
    expect(at, greaterThan(0));
    expect(blocks[at].pictures.single.widthPt, closeTo(120, 1));
    expect(blocks[at].pictures.single.heightPt, closeTo(90, 1));
    expect(blocks[at - 1].text, 'Before the picture');
    expect(blocks[at + 1].text, 'After the picture');
  });

  test('a page with a sidebar beside the main text keeps both columns, side by side, line by line', () async {
    pw.Widget small(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 14),
      child: pw.Text(t, style: const pw.TextStyle(fontSize: 8)),
    );
    pw.Widget main(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 9),
      child: pw.Text(t, style: const pw.TextStyle(fontSize: 10)),
    );
    final pdf = await _pdf(
      () => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 150,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  small('Contact'),
                  small('www.linkedin.com/in/darshan'),
                  small('Top Skills'),
                  small('Test Automation'),
                  small('Selenium'),
                  small('API Testing'),
                ],
              ),
            ),
            pw.SizedBox(width: 20),
            pw.SizedBox(
              width: 300,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Darshan Kumar', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 10),
                  main('Senior QA Automation Engineer'),
                  main('Bengaluru, Karnataka, India'),
                  main('Summary'),
                  main('QA engineer with 8 years of experience.'),
                  main('Experience'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
    final doc = DocxDocument.open(pdfToDocxBytes(pdf)!);
    final table = doc.view().whereType<TableBlock>().single;
    expect(table.rows, hasLength(1));
    expect(table.rows.single, hasLength(2), reason: 'the sidebar and the main text are two cells');
    List<String> cell(int i) => [
      for (final b in table.rows.single[i])
        if (b is ParaBlock && b.text.isNotEmpty) b.text,
    ];
    expect(cell(0), ['Contact', 'www.linkedin.com/in/darshan', 'Top Skills', 'Test Automation', 'Selenium', 'API Testing']);
    expect(cell(1).first, 'Darshan Kumar');
    expect(cell(1), contains('QA engineer with 8 years of experience.'));
  });

  test('a PDF without text gives nothing to convert', () async {
    final pdf = await _pdf(() => [pw.SizedBox(height: 50)]);
    expect(pdfToDocxBytes(pdf), isNull);
    expect(pdfToXlsxBytes(pdf), isNull);
  });

  test('a table in a PDF becomes a sheet, with numbers as numbers', () async {
    final pdf = await _pdf(
      () => [
        pw.Text('Sales by month', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 16),
        pw.TableHelper.fromTextArray(
          headers: ['Month', 'Units', 'Price'],
          data: [
            ['January', '120', '3.50'],
            ['February', '95', '4.25'],
            ['March', '210', '3.90'],
          ],
          cellAlignment: pw.Alignment.centerLeft,
        ),
      ],
    );
    final xlsx = pdfToXlsxBytes(pdf);
    expect(xlsx, isNotNull);
    final sheet = readXlsx(xlsx!).sheets.single;
    expect([for (var c = 0; c < 3; c++) _cell(sheet, 0, c)], ['Month', 'Units', 'Price']);
    expect([for (var c = 0; c < 3; c++) _cell(sheet, 1, c)], ['January', '120.0', '3.5']);
    expect([for (var c = 0; c < 3; c++) _cell(sheet, 3, c)], ['March', '210.0', '3.9']);
  });

  test('plain paragraphs are not mistaken for a table', () async {
    final pdf = await _pdf(() => [pw.Text(paragraph), pw.SizedBox(height: 10), pw.Text(paragraph)]);
    expect(pdfToXlsxBytes(pdf), isNull);
  });
}
