import 'dart:io';
import 'dart:typed_data';

import 'package:doculoom/features/text_edit/docx/docx_document.dart';
import 'package:doculoom/features/text_edit/docx/docx_to_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> _asset(String path) => File(path).readAsBytes();

int _pages(Uint8List pdf) => int.parse(RegExp(r'/Type/Pages/Kids\[[^\]]*\]/Count (\d+)').firstMatch(String.fromCharCodes(pdf))!.group(1)!);

void main() {
  DocxDocument sample() => DocxDocument.open(File('test/fixtures/text_edit/sample.docx').readAsBytesSync());

  test('a Word file becomes a PDF with the page size of the document', () async {
    final doc = sample();
    final pdf = await docxToPdf(doc, loadAsset: _asset, title: 'sample');
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(_pages(pdf), 1);
    expect(String.fromCharCodes(pdf), contains('/MediaBox[0 0 612 792]'));
  });

  test('a long document runs over several pages, with a header and page numbers', () async {
    final doc = sample();
    doc.setHeaderFooter(header: 'Quarterly', footer: 'Fox Ltd', pageNumbers: true);
    var at = doc.paragraphCount - 1;
    for (var i = 0; i < 120; i++) {
      at = doc.insertParagraphAfter(at);
      doc.setParagraphText(at, 'Line number $i of a long document that keeps going so it has to fill the page and move on to the next one.');
    }
    final pdf = await docxToPdf(doc, loadAsset: _asset);
    expect(_pages(pdf), greaterThan(2));
  });

  test('a page break starts a new page', () async {
    final doc = sample();
    doc.insertPageBreakAfter(0);
    final pdf = await docxToPdf(doc, loadAsset: _asset);
    expect(_pages(pdf), 2);
  });
}
