import 'dart:io';

import 'package:doculoom/core/theme/app_theme.dart';
import 'package:doculoom/features/office/presentation/text_to_pdf_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory work;
  setUp(() => work = Directory.systemTemp.createTempSync('text_pdf'));
  tearDown(() => work.deleteSync(recursive: true));

  testWidgets('typed text becomes a PDF named after its first line, with the choices to share or keep it', (tester) async {
    tester.view.physicalSize = const Size(400 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TextToPdfPage(loadAsset: (a) => File(a).readAsBytes(), workDir: () async => work),
      ),
    );
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('text-pdf-make'))).onPressed, isNull, reason: 'nothing to make yet');

    await tester.enterText(find.byKey(const ValueKey('text-pdf-field')), 'Meeting notes: Monday\n\nBuy milk\nCall Sam\n${'More words. ' * 200}');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('text-pdf-make')));
    for (var i = 0; i < 60 && find.byKey(const ValueKey('text-pdf-result')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.byKey(const ValueKey('text-pdf-result')), findsOneWidget);
    expect(find.byKey(const ValueKey('text-pdf-share')), findsOneWidget);
    expect(find.byKey(const ValueKey('text-pdf-files')), findsOneWidget);
    expect(find.byKey(const ValueKey('text-pdf-library')), findsOneWidget);
    final pdf = File('${work.path}/text_pdf/Meeting notes Monday.pdf');
    expect(pdf.existsSync(), isTrue);
    expect(String.fromCharCodes(pdf.readAsBytesSync().take(5)), '%PDF-');

    await tester.enterText(find.byKey(const ValueKey('text-pdf-field')), 'Changed');
    await tester.pump();
    expect(find.byKey(const ValueKey('text-pdf-result')), findsNothing, reason: 'the PDF no longer matches the text');
  });
}
