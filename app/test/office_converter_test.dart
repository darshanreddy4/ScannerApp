import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pdf/widgets.dart' as pw;
import 'package:doculoom/features/text_edit/docx/docx_document.dart';
import 'package:doculoom/core/error/failures.dart';
import 'package:doculoom/core/error/result.dart';
import 'package:doculoom/features/importer/domain/importer.dart';
import 'package:doculoom/features/office/convert/office_converter.dart';
import 'package:doculoom/features/office/sheets/data/xlsx_reader.dart';
import 'package:doculoom/features/office/slides/data/deck_editor.dart';
import 'package:doculoom/features/office/slides/data/pptx_package.dart';
import 'package:doculoom/features/office/slides/data/slide_export.dart';
import 'package:doculoom/features/office/sheets/domain/sheet_model.dart';

class _Importer implements DocumentImporter {
  _Importer(this.pages);
  final List<String> pages;

  @override
  Future<Result<ImportedDocument>> import({required ImportKind kind, required String path, ImportProgress? onProgress}) async =>
      Ok(ImportedDocument(title: 'x', imagePaths: pages));
}

String fixture(String name) => File('test/fixtures/office/$name').absolute.path;

int pageCount(File f) => RegExp(r'/Type\s*/Page(?![a-z])').allMatches(String.fromCharCodes(f.readAsBytesSync())).length;

void main() {
  late Directory work;
  late OfficeConverter converter;
  late String photo;

  setUp(() {
    work = Directory.systemTemp.createTempSync('office_conv');
    final image = img.Image(width: 64, height: 48)..clear(img.ColorRgb8(200, 40, 40));
    photo = p.join(work.path, 'photo.png');
    File(photo).writeAsBytesSync(img.encodePng(image));
    converter = OfficeConverter(
      workDir: () async => work,
      loadAsset: (a) => File(a).readAsBytes(),
      slideConversions: SlideConverter(importer: _Importer([photo, photo])).convert,
    );
  });

  tearDown(() => work.deleteSync(recursive: true));

  testWidgets('Excel to PDF and Excel to CSV', (tester) async {
    await tester.runAsync(() async {
      final pdf = (await converter.convert(OfficeConversion.xlsxToPdf, [fixture('basic.xlsx')])).single;
      expect(pdf.name, 'basic.pdf');
      expect(pageCount(File(pdf.path)), 2, reason: 'one page for each visible sheet');

      final csvs = await converter.convert(OfficeConversion.xlsxToCsv, [fixture('basic.xlsx')]);
      expect(csvs.map((c) => c.name), ['basic_Sales.csv', 'basic_Notes.csv']);
      expect(File(csvs.first.path).readAsBytesSync().take(3), [0xEF, 0xBB, 0xBF], reason: 'a byte-order mark so Excel reads accents correctly');
      final sales = File(csvs.first.path).readAsStringSync();
      expect(sales, contains('Item,Qty,Price,Total,Date,TRUE\r\n'));
      expect(sales, contains('Apple,3,1.50,4.5,2024-03-02,#DIV/0!'), reason: 'formulas without stored results are calculated');
      expect(sales, contains('Sum,,,'));
      expect(File(csvs.last.path).readAsStringSync(), contains('"line1\nline2 & <tag>"'));
    });
  });

  testWidgets('Word to PDF keeps the pages, PDF to Word keeps the words, PDF to Excel finds the tables', (tester) async {
    await tester.runAsync(() async {
      final pdf = (await converter.convert(OfficeConversion.docxToPdf, ['test/fixtures/text_edit/sample.docx'])).single;
      expect(pdf.name, 'sample.pdf');
      expect(pdf.mimeType, 'application/pdf');
      expect(String.fromCharCodes(File(pdf.path).readAsBytesSync().take(5)), '%PDF-');

      final regular = pw.Font.ttf(ByteData.sublistView(File('assets/fonts/Roboto-Regular.ttf').readAsBytesSync()));
      final doc = pw.Document(
        theme: pw.ThemeData.withFont(base: regular, bold: regular),
      );
      doc.addPage(
        pw.Page(
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Prices'),
              pw.SizedBox(height: 12),
              pw.TableHelper.fromTextArray(
                headers: ['Item', 'Qty'],
                data: [
                  ['Pen', '4'],
                  ['Ink', '9'],
                ],
                cellAlignment: pw.Alignment.centerLeft,
              ),
            ],
          ),
        ),
      );
      final source = File(p.join(work.path, 'prices.pdf'))..writeAsBytesSync(await doc.save());

      final word = (await converter.convert(OfficeConversion.pdfToDocx, [source.path])).single;
      expect(word.openAs, 'docx');
      final text = [
        for (final b in DocxDocument.open(File(word.path).readAsBytesSync()).view())
          if (b is ParaBlock) b.text,
      ].join('\n');
      expect(text, contains('Prices'));
      expect(text, contains('Pen'));

      final sheet = (await converter.convert(OfficeConversion.pdfToXlsx, [source.path])).single;
      expect(sheet.openAs, 'sheet');
      final wb = readXlsx(File(sheet.path).readAsBytesSync());
      expect(wb.sheets.single.name, 'Table 1');
      expect((wb.sheets.single.cellAt(1, 1).value as NumberValue).number, 4);

      final blank = File(p.join(work.path, 'blank.pdf'));
      final empty = pw.Document()..addPage(pw.Page(build: (_) => pw.SizedBox()));
      blank.writeAsBytesSync(await empty.save());
      await expectLater(converter.convert(OfficeConversion.pdfToDocx, [blank.path]), throwsA(isA<ImportFailure>()));
      await expectLater(converter.convert(OfficeConversion.pdfToXlsx, [blank.path]), throwsA(isA<ImportFailure>()));
    });
  });

  testWidgets('CSV to Excel gives a workbook that opens again', (tester) async {
    await tester.runAsync(() async {
      final csv = File(p.join(work.path, 'data.csv'))..writeAsStringSync('a;b\n1;2,5\nx;2024-01-31\n');
      final result = (await converter.convert(OfficeConversion.csvToXlsx, [csv.path])).single;
      expect(result.openAs, 'sheet');
      final wb = readXlsx(File(result.path).readAsBytesSync());
      expect((wb.sheets.first.cellAt(1, 0).value as NumberValue).number, 1);
      expect((wb.sheets.first.cellAt(2, 1).value as NumberValue).number, 45322);
    });
  });

  testWidgets('PowerPoint to PDF and to pictures', (tester) async {
    await tester.runAsync(() async {
      final pdf = (await converter.convert(OfficeConversion.pptxToPdf, [fixture('deck.pptx')])).single;
      expect(pageCount(File(pdf.path)), 3);
      final images = await converter.convert(OfficeConversion.pptxToImages, [fixture('deck.pptx')]);
      expect(images.map((i) => i.name), ['deck_slide_1.jpg', 'deck_slide_2.jpg', 'deck_slide_3.jpg']);
      final decoded = img.decodeJpg(File(images.first.path).readAsBytesSync())!;
      expect(decoded.width, 1600);
      expect(decoded.height, closeTo(900, 2));
    });
  });

  testWidgets('pictures and PDF pages to PowerPoint', (tester) async {
    await tester.runAsync(() async {
      final fromPictures = (await converter.convert(OfficeConversion.imagesToPptx, [photo, photo, photo])).single;
      expect(fromPictures.openAs, 'slides');
      final deck = await PptxDeck.open(File(fromPictures.path).readAsBytesSync());
      expect(deck.slides, hasLength(3));
      final editor = DeckEditor(deck);
      final shapes = editor.view(deck.slides.first).shapes;
      expect(shapes, hasLength(1));
      expect(shapes.single.media, isNotNull);
      expect(shapes.single.frame.w / shapes.single.frame.h, closeTo(64 / 48, 0.01));

      final fromPdf = (await converter.convert(OfficeConversion.pdfToPptx, [fixture('basic.xlsx')])).single;
      expect((await PptxDeck.open(File(fromPdf.path).readAsBytesSync())).slides, hasLength(2));
    });
  });

  testWidgets('bad input gives a clear failure', (tester) async {
    await tester.runAsync(() async {
      final bad = File(p.join(work.path, 'bad.xlsx'))..writeAsBytesSync([1, 2, 3]);
      await expectLater(converter.convert(OfficeConversion.xlsxToPdf, [bad.path]), throwsA(isA<ImportFailure>()));
      final badPptx = File(p.join(work.path, 'bad.pptx'))..writeAsBytesSync([1, 2, 3]);
      await expectLater(converter.convert(OfficeConversion.pptxToPdf, [badPptx.path]), throwsA(isA<ImportFailure>()));
      await expectLater(converter.convert(OfficeConversion.xlsxToPdf, const []), throwsA(isA<ImportFailure>()));
    });
  });
}
