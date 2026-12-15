import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;

import '../../../core/error/failures.dart';
import '../../pdf_tools/data/security/pdf_security.dart' show WrongPasswordException;
import '../../text_edit/docx/docx_edit_cubit.dart' show maxDocxBytes;
import '../../text_edit/docx/docx_document.dart';
import '../../text_edit/docx/docx_to_pdf.dart';
import '../sheets/data/csv.dart';
import '../sheets/data/sheet_renderer.dart';
import '../sheets/data/xlsx_merge.dart';
import '../sheets/data/xlsx_reader.dart';
import '../sheets/data/xlsx_writer.dart';
import '../sheets/domain/formula.dart';
import '../sheets/domain/sheet_model.dart';
import 'pdf_to_docx.dart';
import 'pdf_to_office.dart';

/// A file a conversion produced.
class ConvertedFile {
  const ConvertedFile({required this.path, required this.name, required this.mimeType, this.openAs});
  final String path;
  final String name;
  final String mimeType;

  /// "sheet" or "slides" when the result can be opened in the matching editor.
  final String? openAs;
}

enum OfficeConversion {
  xlsxToPdf(
    title: 'Excel to PDF',
    description: 'Turn every sheet of an Excel workbook into pages of a PDF.',
    extensions: ['xlsx'],
    pickLabel: 'Choose an Excel file',
  ),
  xlsxToCsv(
    title: 'Excel to CSV',
    description: 'Save each sheet of an Excel workbook as a CSV text file that any app can read.',
    extensions: ['xlsx'],
    pickLabel: 'Choose an Excel file',
  ),
  csvToXlsx(
    title: 'CSV to Excel',
    description: 'Turn a CSV file into an Excel workbook, with numbers and dates recognised.',
    extensions: ['csv', 'tsv', 'txt'],
    pickLabel: 'Choose a CSV file',
  ),
  mergeXlsx(
    title: 'Merge Excel files',
    description: 'Join the sheets of two or more Excel workbooks into one new workbook. Your original files stay as they are.',
    extensions: ['xlsx'],
    pickLabel: 'Choose Excel files',
    multiple: true,
    actionLabel: 'Merge',
  ),
  pptxToPdf(
    title: 'PowerPoint to PDF',
    description: 'Turn every slide of a presentation into a page of a PDF.',
    extensions: ['pptx'],
    pickLabel: 'Choose a PowerPoint file',
  ),
  pptxToImages(title: 'PowerPoint to images', description: 'Save every slide as a JPG picture.', extensions: ['pptx'], pickLabel: 'Choose a PowerPoint file'),
  imagesToPptx(
    title: 'Images to PowerPoint',
    description: 'Put photos or scans on slides, one per slide, in a new presentation.',
    extensions: ['jpg', 'jpeg', 'png'],
    pickLabel: 'Choose pictures',
    multiple: true,
  ),
  pdfToPptx(
    title: 'PDF to PowerPoint',
    description: 'Turn every page of a PDF into a slide. Pages become pictures, so the text is not editable.',
    extensions: ['pdf'],
    pickLabel: 'Choose a PDF',
  ),
  docxToPdf(
    title: 'Word to PDF',
    description: 'Turn a Word document into a PDF with the same pages, text and pictures.',
    extensions: ['docx'],
    pickLabel: 'Choose a Word file',
  ),
  pdfToDocx(
    title: 'PDF to Word',
    description:
        'Turn a PDF into a Word document you can edit. The pages keep their size, columns, spacing, alignment, fonts and pictures. A scanned PDF has no text to turn.',
    extensions: ['pdf'],
    pickLabel: 'Choose a PDF',
  ),
  pdfToXlsx(
    title: 'PDF to Excel',
    description: 'Find the tables in a PDF and put each one on its own sheet of an Excel workbook.',
    extensions: ['pdf'],
    pickLabel: 'Choose a PDF',
  );

  const OfficeConversion({
    required this.title,
    required this.description,
    required this.extensions,
    required this.pickLabel,
    this.multiple = false,
    this.actionLabel = 'Convert',
  });
  final String actionLabel;
  final String title;
  final String description;
  final List<String> extensions;
  final String pickLabel;
  final bool multiple;

  bool get isSlides => const {pptxToPdf, pptxToImages, imagesToPptx, pdfToPptx}.contains(this);
  bool get isSheets => const {xlsxToPdf, xlsxToCsv, csvToXlsx, mergeXlsx, pdfToXlsx}.contains(this);
}

const _xlsxMime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
const _docxMime = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

Future<Uint8List> _bundleAsset(String path) async => (await rootBundle.load(path)).buffer.asUint8List();

/// Top level for the same reason as [_csvToXlsxInBackground].
Future<Uint8List?> _pdfToDocx(Uint8List pdf) => Isolate.run(() => pdfToDocxBytes(pdf));

Future<Uint8List?> _pdfToXlsx(Uint8List pdf) => Isolate.run(() => pdfToXlsxBytes(pdf));

/// Top level so the closure cannot capture the caller's callbacks, which cannot be sent to another isolate.
Future<Uint8List> _csvToXlsxInBackground(Uint8List bytes) => Isolate.run(() => writeXlsx(workbookFromCsv(parseCsv(decodeCsvBytes(bytes)))));

Future<MergeResult> _mergeInBackground(List<MergeInput> files) => Isolate.run(() => mergeXlsx(files));

/// Runs the Office conversions. Everything happens on the device.
class OfficeConverter {
  OfficeConverter({required Future<Directory> Function() workDir, this.slideConversions, Future<Uint8List> Function(String asset) loadAsset = _bundleAsset})
    : _workDir = workDir,
      _loadAsset = loadAsset;

  final Future<Directory> Function() _workDir;
  final Future<Uint8List> Function(String asset) _loadAsset;

  /// Handles the slide conversions; set once the slide module is registered.
  final Future<List<ConvertedFile>> Function(OfficeConversion kind, List<String> inputs, Directory out, void Function(String progress) onProgress)?
  slideConversions;

  Future<Directory> _outDir() async =>
      Directory(p.join((await _workDir()).path, 'office_out', '${DateTime.now().microsecondsSinceEpoch}')).create(recursive: true);

  Future<List<ConvertedFile>> convert(OfficeConversion kind, List<String> inputs, {void Function(String progress)? onProgress}) async {
    if (inputs.isEmpty) throw const ImportFailure('Choose a file first.');
    final out = await _outDir();
    void progress(String s) => onProgress?.call(s);
    try {
      switch (kind) {
        case OfficeConversion.xlsxToPdf:
          final wb = await _readWorkbook(inputs.first);
          final target = p.join(out.path, '${p.basenameWithoutExtension(inputs.first)}.pdf');
          final sheets = wb.visibleSheets;
          await SheetRenderer(
            workbook: wb,
          ).exportPdf(sheets, workDir: Directory(p.join(out.path, 'pages')), outputPath: target, onProgress: (d, t) => progress('Drawing page $d of $t'));
          return [ConvertedFile(path: target, name: p.basename(target), mimeType: 'application/pdf')];
        case OfficeConversion.xlsxToCsv:
          final wb = await _readWorkbook(inputs.first);
          final base = p.basenameWithoutExtension(inputs.first);
          final files = <ConvertedFile>[];
          for (final s in wb.visibleSheets) {
            final safe = s.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
            final name = wb.visibleSheets.length == 1 ? '$base.csv' : '${base}_$safe.csv';
            final path = p.join(out.path, name);
            await File(path).writeAsBytes([0xEF, 0xBB, 0xBF, ...utf8.encode(sheetToCsv(s, wb.styles, date1904: wb.date1904))], flush: true);
            files.add(ConvertedFile(path: path, name: name, mimeType: 'text/csv'));
          }
          return files;
        case OfficeConversion.csvToXlsx:
          final bytes = await File(inputs.first).readAsBytes();
          final data = await _csvToXlsxInBackground(bytes);
          final name = '${p.basenameWithoutExtension(inputs.first)}.xlsx';
          final path = p.join(out.path, name);
          await File(path).writeAsBytes(data, flush: true);
          return [ConvertedFile(path: path, name: name, mimeType: _xlsxMime, openAs: 'sheet')];
        case OfficeConversion.mergeXlsx:
          if (inputs.length < 2) throw const ImportFailure('Choose at least two Excel files to merge.');
          final files = [for (final path in inputs) MergeInput(p.basename(path), await File(path).readAsBytes())];
          final result = await _mergeInBackground(files);
          final name = '${p.basenameWithoutExtension(inputs.first)}_merged.xlsx';
          final path = p.join(out.path, name);
          await File(path).writeAsBytes(result.bytes, flush: true);
          return [ConvertedFile(path: path, name: name, mimeType: _xlsxMime, openAs: 'sheet')];
        case OfficeConversion.docxToPdf:
          final input = File(inputs.first);
          if (await input.length() > maxDocxBytes) throw const ImportFailure('This file is too large to convert on a phone (over 40 MB).');
          final base = p.basenameWithoutExtension(inputs.first);
          progress('Making the PDF');
          final data = await docxToPdf(DocxDocument.open(await input.readAsBytes()), loadAsset: _loadAsset, title: base);
          final name = '$base.pdf';
          final path = p.join(out.path, name);
          await File(path).writeAsBytes(data, flush: true);
          return [ConvertedFile(path: path, name: name, mimeType: 'application/pdf')];
        case OfficeConversion.pdfToDocx:
          final data = await _pdfToDocx(await File(inputs.first).readAsBytes());
          if (data == null) throw const ImportFailure('This PDF has no text to turn into a Word file. It may be a scan; try OCR and translate instead.');
          final name = '${p.basenameWithoutExtension(inputs.first)}.docx';
          final path = p.join(out.path, name);
          await File(path).writeAsBytes(data, flush: true);
          return [ConvertedFile(path: path, name: name, mimeType: _docxMime, openAs: 'docx')];
        case OfficeConversion.pdfToXlsx:
          final data = await _pdfToXlsx(await File(inputs.first).readAsBytes());
          if (data == null) throw const ImportFailure('No tables were found in this PDF. For a photo or a scan of a table, use Table to Excel.');
          final name = '${p.basenameWithoutExtension(inputs.first)}.xlsx';
          final path = p.join(out.path, name);
          await File(path).writeAsBytes(data, flush: true);
          return [ConvertedFile(path: path, name: name, mimeType: _xlsxMime, openAs: 'sheet')];
        default:
          final handler = slideConversions;
          if (handler == null) throw const ExportFailure('This conversion is not available.');
          return await handler(kind, inputs, out, progress);
      }
    } on Failure {
      rethrow;
    } on XlsxFormatException catch (e) {
      throw ImportFailure(e.message);
    } on DocxFormatException catch (e) {
      throw ImportFailure(e.message);
    } on WrongPasswordException {
      throw const ImportFailure('This PDF is locked. Remove its password first with Lock or unlock PDF.');
    } on SheetTooLargeException catch (e) {
      throw ExportFailure('This workbook would make ${e.pages} pages, which is too many for one PDF. Try Excel to CSV instead.');
    } catch (e) {
      throw ExportFailure('The conversion did not work. The file may be damaged or in an unsupported format.', cause: e);
    }
  }

  Future<Workbook> _readWorkbook(String path) async {
    final bytes = await File(path).readAsBytes();
    final wb = await Isolate.run(() => readXlsx(bytes));
    calculateMissingResults(wb);
    return wb;
  }
}
