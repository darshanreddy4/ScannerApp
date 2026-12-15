import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Makes a PDF of plain text: line breaks are kept, long lines wrap, the text runs over as many pages as it needs and each page is numbered.
/// The font is Carlito, with Roboto and Tajawal for letters it lacks.
Future<Uint8List> textToPdf(
  String text, {
  required Future<Uint8List> Function(String asset) loadAsset,
  bool letter = false,
  double fontSize = 12,
  String? title,
}) async {
  pw.Font font(Uint8List bytes) => pw.Font.ttf(bytes.buffer.asByteData(bytes.offsetInBytes, bytes.lengthInBytes));
  final regular = font(await loadAsset('assets/docfonts/Carlito-Regular.ttf'));
  final bold = font(await loadAsset('assets/docfonts/Carlito-Bold.ttf'));
  final fallback = [font(await loadAsset('assets/fonts/Roboto-Regular.ttf')), font(await loadAsset('assets/fonts/Tajawal-Regular.ttf'))];
  final style = pw.TextStyle(font: regular, fontSize: fontSize, lineSpacing: fontSize * 0.25, fontFallback: fallback);

  final pdf = pw.Document(compress: true, title: title, creator: 'Doculoom');
  pdf.addPage(
    pw.MultiPage(
      maxPages: 5000,
      pageTheme: pw.PageTheme(
        pageFormat: letter ? PdfPageFormat.letter : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(56, 56, 56, 64),
        theme: pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: fallback),
      ),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          '${context.pageNumber} / ${context.pagesCount}',
          style: pw.TextStyle(font: regular, fontSize: 9, color: PdfColors.grey600),
        ),
      ),
      build: (_) => [
        pw.RichText(
          overflow: pw.TextOverflow.span,
          text: pw.TextSpan(text: text.replaceAll('\t', '    ').replaceAll('\r\n', '\n'), style: style),
        ),
      ],
    ),
  );
  return pdf.save();
}
