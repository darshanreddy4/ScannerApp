import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:doculoom/features/documents/domain/entities/scanned_document.dart';
import 'package:doculoom/features/documents/presentation/widgets/document_widgets.dart';

ScannedDocument doc(String? path) =>
    ScannedDocument(id: 'a', title: 'T', createdAt: DateTime(2026), updatedAt: DateTime(2026), pages: const [], filePath: path);

void main() {
  test('each kind of document has its own short code and colour', () {
    expect(docTypeCode(doc('/x/a.pdf')), 'PDF');
    expect(docTypeCode(doc('/x/a.docx')), 'DOCX');
    expect(docTypeCode(doc('/x/a.xlsx')), 'XLSX');
    expect(docTypeCode(doc('/x/a.pptx')), 'PPTX');
    expect(docTypeCode(doc(null)), 'SCAN');
    expect(docTypeCode(doc('/x/a.verylong')), 'VERY', reason: 'the ribbon is small, so the code is cut at four letters');
    expect(docTypeCode(doc('/x/noextension')), 'FILE');

    final colours = {
      for (final p in ['/a.pdf', '/a.docx', '/a.xlsx', '/a.pptx', '/a.png']) docTypeColor(doc(p)),
    };
    colours.add(docTypeColor(doc(null)));
    expect(colours.length, 6, reason: 'PDF, Word, Excel, PowerPoint, pictures and scans can be told apart by colour');
  });

  testWidgets('the ribbon on a thumbnail names the type', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DocTypeRibbon(document: doc('/x/a.pdf'))),
      ),
    );
    expect(find.text('PDF'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DocTypeRibbon(document: doc(null))),
      ),
    );
    expect(find.text('SCAN'), findsOneWidget);
  });
}
