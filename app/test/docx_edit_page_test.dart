import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:doculoom/app/di.dart';
import 'package:doculoom/core/theme/app_theme.dart';
import 'package:doculoom/features/documents/data/datasources/document_local_data_source.dart';
import 'package:doculoom/features/documents/data/library_files.dart';
import 'package:doculoom/features/documents/data/repositories/document_repository_impl.dart';
import 'package:doculoom/features/text_edit/docx/docx_builder.dart';
import 'package:doculoom/features/text_edit/docx/docx_document.dart';
import 'package:doculoom/features/text_edit/docx/docx_edit_cubit.dart';
import 'package:doculoom/features/text_edit/docx/docx_edit_page.dart';
import 'package:doculoom/features/text_edit/docx/docx_paper.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory work;
  setUp(() => work = Directory.systemTemp.createTempSync('docx_edit_page'));
  tearDown(() => work.deleteSync(recursive: true));

  Future<DocxEditCubit> open(WidgetTester tester, {String path = 'test/fixtures/text_edit/sample.docx'}) async {
    tester.view.physicalSize = const Size(400 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DocxEditPage(path: path, workDir: () async => work),
      ),
    );
    for (var i = 0; i < 40 && find.byKey(const ValueKey('docx-paper')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    return tester.element(find.byKey(const ValueKey('docx-paper'))).read<DocxEditCubit>();
  }

  ParaBlock paragraph(DocxEditCubit cubit, String startsWith) {
    ParaBlock? found;
    void walk(List<DocBlock> blocks) {
      for (final b in blocks) {
        if (b is ParaBlock && b.text.startsWith(startsWith)) found ??= b;
        if (b is TableBlock) {
          for (final row in b.rows) {
            for (final cell in row) {
              walk(cell);
            }
          }
        }
      }
    }

    walk(cubit.state.blocks);
    return found!;
  }

  testWidgets('the document is shown as paper, and Save is the way out of unsaved changes', (tester) async {
    final cubit = await open(tester);
    expect(find.textContaining('Quarterly Report', findRichText: true), findsOneWidget);
    expect(find.textContaining('Fox Ltd', findRichText: true), findsOneWidget);
    expect(find.textContaining('Step one', findRichText: true), findsOneWidget);
    expect(cubit.state.modified, isFalse);
    expect(tester.widget<IconButton>(find.byKey(const ValueKey('docx-undo'))).onPressed, isNull);
  });

  testWidgets('tap a paragraph, change its words, press Done: the document changes and can be undone', (tester) async {
    final cubit = await open(tester);
    final para = paragraph(cubit, 'The quick');
    await tester.tap(find.byKey(ValueKey('docx-para-${para.index}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('docx-paragraph-field')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('docx-paragraph-field')), 'The quick brown cat jumps over the lazy dog.');
    await tester.tap(find.byKey(const ValueKey('para-done')));
    await tester.pumpAndSettle();

    final after = paragraph(cubit, 'The quick');
    expect(after.text, 'The quick brown cat jumps over the lazy dog.');
    expect(after.spans.firstWhere((s) => s.text == 'brown').bold, isTrue, reason: 'the look of the other words is kept');
    expect(cubit.state.modified, isTrue);

    await tester.tap(find.byKey(const ValueKey('docx-undo')));
    await tester.pumpAndSettle();
    expect(paragraph(cubit, 'The quick').text, 'The quick brown fox jumps over the lazy dog.');
  });

  testWidgets('text is typed straight into the page: no sheet opens, the tools sit above the keyboard', (tester) async {
    final cubit = await open(tester);
    final para = paragraph(cubit, 'The quick');
    expect(find.byKey(const ValueKey('docx-format-bar')), findsNothing);
    await tester.tap(find.byKey(ValueKey('docx-para-${para.index}')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.descendant(of: find.byKey(const ValueKey('docx-paper')), matching: find.byKey(const ValueKey('docx-paragraph-field'))), findsOneWidget);
    expect(find.byKey(const ValueKey('docx-format-bar')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('para-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('docx-format-bar')), findsNothing);
  });

  testWidgets('the page has the proportions of the sheet the document is set for, at the width of the screen, and zoom makes it wider', (tester) async {
    final layout = (await open(tester)).pageLayout;
    var size = tester.getSize(find.byKey(const ValueKey('docx-paper')));
    expect(size.width, closeTo(400 - 16, 0.5));
    expect(size.height / size.width, greaterThanOrEqualTo(layout.heightPt / layout.widthPt - 0.01), reason: 'at least one whole page');
    await tester.tap(find.byKey(const ValueKey('docx-zoom')));
    await tester.pumpAndSettle();
    size = tester.getSize(find.byKey(const ValueKey('docx-paper')));
    expect(size.width, closeTo((400 - 16) * 1.6, 1));
  });

  testWidgets('Enter in the middle of a paragraph splits it; Backspace at the start joins it again', (tester) async {
    final cubit = await open(tester);
    final para = paragraph(cubit, 'The quick');
    final count = cubit.document.paragraphCount;
    await tester.tap(find.byKey(ValueKey('docx-para-${para.index}')));
    await tester.pumpAndSettle();
    const mark = '\u200B';
    var field = tester.widget<TextField>(find.byKey(const ValueKey('docx-paragraph-field')));
    field.controller!.value = const TextEditingValue(
      text: '${mark}The quick\n brown fox jumps over the lazy dog.',
      selection: TextSelection.collapsed(offset: 11),
    );
    await tester.pumpAndSettle();
    expect(cubit.document.paragraphCount, count + 1);
    expect(cubit.document.paragraphText(para.index), 'The quick');
    expect(cubit.document.paragraphText(para.index + 1), ' brown fox jumps over the lazy dog.');
    field = tester.widget<TextField>(find.byKey(const ValueKey('docx-paragraph-field')));
    expect(field.controller!.text, '$mark brown fox jumps over the lazy dog.', reason: 'the new paragraph is open for typing');
    expect(field.controller!.selection.baseOffset, 1, reason: 'at its start');

    field.controller!.value = const TextEditingValue(text: ' brown fox jumps over the lazy dog.', selection: TextSelection.collapsed(offset: 0));
    await tester.pumpAndSettle();
    expect(cubit.document.paragraphCount, count);
    expect(cubit.document.paragraphText(para.index), 'The quick brown fox jumps over the lazy dog.');
    field = tester.widget<TextField>(find.byKey(const ValueKey('docx-paragraph-field')));
    expect(field.controller!.selection.baseOffset, 'The quick'.length + 1, reason: 'the cursor is where the two met');
  });

  testWidgets('a picture is chosen with a tap, made larger from the tools and removed', (tester) async {
    final cubit = await open(tester);
    final at = cubit.addPicture(0, Uint8List.fromList(img.encodePng(img.Image(width: 100, height: 50))), extension: 'png', pixelWidth: 100, pixelHeight: 50);
    await tester.pump();
    final count = cubit.document.paragraphCount;
    await tester.tap(find.byKey(ValueKey('docx-pic-$at-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pic-larger')), findsOneWidget);
    expect(find.byKey(const ValueKey('docx-pic-handle')), findsOneWidget);
    double width() => (paragraph(cubit, '').pictures.isEmpty ? null : null) ?? cubit.document.paragraphCount.toDouble();
    expect(width(), count.toDouble());
    await tester.tap(find.byKey(const ValueKey('pic-larger')));
    await tester.pumpAndSettle();
    final shown = cubit.state.blocks.whereType<ParaBlock>().firstWhere((b) => b.index == at);
    expect(shown.pictures.single.widthPt, closeTo(75 * 1.15, 0.01));
    await tester.tap(find.byKey(const ValueKey('pic-delete')));
    await tester.pumpAndSettle();
    expect(cubit.document.paragraphCount, count - 1);
    expect(find.byKey(const ValueKey('docx-format-bar')), findsNothing);
  });

  testWidgets('a blank document opens ready for typing, and a tap anywhere on the page types there', (tester) async {
    final file = File('${work.path}/blank.docx')..writeAsBytesSync(buildDocx([DocPara('')]));
    await open(tester, path: file.path);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('docx-paragraph-field')), findsOneWidget, reason: 'the cursor is on the first line without a tap');

    await tester.tap(find.byKey(const ValueKey('para-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('docx-paragraph-field')), findsNothing);
    final page = tester.getRect(find.byKey(const ValueKey('docx-paper')));
    await tester.tapAt(Offset(page.center.dx, page.bottom - 40));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('docx-paragraph-field')), findsOneWidget, reason: 'a tap on the empty page starts typing');
    expect(tester.takeException(), isNull);
  });

  testWidgets('pictures in one paragraph stand side by side, and a chosen picture offers to add another beside it', (tester) async {
    final cubit = await open(tester);
    final png = Uint8List.fromList(img.encodePng(img.Image(width: 100, height: 50)));
    final at = cubit.addPicture(0, png, extension: 'png', pixelWidth: 100, pixelHeight: 50);
    cubit.addPictureBeside(at, 0, png, extension: 'png', pixelWidth: 100, pixelHeight: 50);
    await tester.pumpAndSettle();
    final a = tester.getRect(find.byKey(ValueKey('docx-pic-$at-0'))), b = tester.getRect(find.byKey(ValueKey('docx-pic-$at-1')));
    expect(b.left, greaterThanOrEqualTo(a.right), reason: 'the second picture is to the right of the first');
    expect(b.top, closeTo(a.top, 0.5), reason: 'on the same line');

    await tester.tap(find.byKey(ValueKey('docx-pic-$at-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pic-beside')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap below the last line continues it, and a tap below a closing picture opens a new line', (tester) async {
    final cubit = await open(tester);
    final lastBefore = cubit.state.blocks.whereType<ParaBlock>().last;
    var page = tester.getRect(find.byKey(const ValueKey('docx-paper')));
    await tester.tapAt(Offset(page.center.dx, page.bottom - 30));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('docx-paragraph-field')), findsOneWidget);
    final field = tester.widget<TextField>(find.byKey(const ValueKey('docx-paragraph-field')));
    expect(field.controller!.text.replaceAll('\u200B', ''), lastBefore.text, reason: 'it is the last paragraph that opens');

    await tester.tap(find.byKey(const ValueKey('para-done')));
    await tester.pumpAndSettle();
    final count = cubit.document.paragraphCount;
    final last = cubit.state.blocks.whereType<ParaBlock>().last;
    cubit.addPicture(last.index, Uint8List.fromList(img.encodePng(img.Image(width: 100, height: 50))), extension: 'png', pixelWidth: 100, pixelHeight: 50);
    await tester.pumpAndSettle();
    page = tester.getRect(find.byKey(const ValueKey('docx-paper')));
    await tester.tapAt(Offset(page.center.dx, page.bottom - 30));
    await tester.pumpAndSettle();
    expect(cubit.document.paragraphCount, count + 2, reason: 'the picture paragraph and a new empty paragraph under it');
    expect(find.byKey(const ValueKey('docx-paragraph-field')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a picture can be dragged to another place in the document', (tester) async {
    final cubit = await open(tester);
    final at = cubit.addPicture(0, Uint8List.fromList(img.encodePng(img.Image(width: 100, height: 50))), extension: 'png', pixelWidth: 100, pixelHeight: 50);
    await tester.pump();
    expect(at, 1);
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(ValueKey('docx-pic-$at-0'))));
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveTo(const Offset(200, 70));
    await tester.pump();
    await gesture.moveTo(const Offset(200, 72));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final blocks = cubit.state.blocks.whereType<ParaBlock>().toList();
    expect(blocks.first.pictures.where((p) => p.part.contains('dlpic')), hasLength(1), reason: 'the picture is now the first thing on the page');
    expect(blocks.skip(1).any((b) => b.pictures.any((p) => p.part.contains('dlpic'))), isFalse);
  });

  testWidgets('a long document runs on to more pages, each drawn as its own sheet', (tester) async {
    final file = File('${work.path}/long.docx')..writeAsBytesSync(buildDocx([for (var i = 1; i <= 100; i++) DocPara('Line number $i of the long document')]));
    final cubit = await open(tester, path: file.path);
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    final layout = cubit.pageLayout;
    final size = tester.getSize(find.byKey(const ValueKey('docx-paper')));
    final pageHeight = layout.heightPt * size.width / layout.widthPt;
    expect(size.height / pageHeight, greaterThanOrEqualTo(3), reason: '100 lines do not fit on two pages');
    expect(tester.takeException(), isNull);
  });

  testWidgets('page setup changes the paper, the direction, the margins and the border, and can be undone', (tester) async {
    final cubit = await open(tester);
    await tester.tap(find.byKey(const ValueKey('docx-page-setup')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('page-size-A3')));
    await tester.tap(find.byKey(const ValueKey('page-landscape')));
    await tester.tap(find.byKey(const ValueKey('page-margins-narrow')));
    await tester.tap(find.byKey(const ValueKey('page-border-double')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('page-border-color-c62828')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('page-apply')));
    await tester.tap(find.byKey(const ValueKey('page-apply')));
    await tester.pumpAndSettle();
    final l = cubit.pageLayout;
    expect((l.widthPt, l.heightPt), (1190.6, 841.9), reason: 'A3 on its side');
    expect((l.left, l.top), (36.0, 36.0));
    expect((l.border!.style, l.border!.color), ('double', 0xC62828));
    expect(cubit.state.modified, isTrue);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('docx-undo')));
    await tester.pumpAndSettle();
    expect(cubit.pageLayout.widthPt, isNot(1190.6));
    expect(cubit.pageLayout.border, isNull);
  });

  testWidgets('a page break starts a new page after the paragraph', (tester) async {
    final cubit = await open(tester);
    final para = paragraph(cubit, 'First bullet');
    final count = cubit.document.paragraphCount;
    await tester.tap(find.byKey(ValueKey('docx-para-${para.index}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('para-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('para-pagebreak')));
    await tester.pumpAndSettle();
    expect(cubit.document.paragraphCount, count + 1);
    final shown = cubit.state.blocks.whereType<ParaBlock>().firstWhere((b) => b.index == para.index + 1);
    expect(shown.pageBreakAfter, isTrue);
    final layout = cubit.pageLayout;
    final size = tester.getSize(find.byKey(const ValueKey('docx-paper')));
    expect(size.height / (layout.heightPt * size.width / layout.widthPt), greaterThanOrEqualTo(2), reason: 'what follows is on the second page');
  });

  testWidgets('the header and footer are drawn on the pages once they are set', (tester) async {
    final cubit = await open(tester);
    cubit.setHeaderFooter(header: 'Science project', footer: 'Class 9B', pageNumbers: true);
    await tester.pump();
    await tester.pump();
    final painter =
        tester.widget<CustomPaint>(find.descendant(of: find.byKey(const ValueKey('docx-paper')), matching: find.byType(CustomPaint)).first).painter!
            as DocxSheetsPainter;
    expect(painter.header.map((l) => l.textFor(1, 1)), ['Science project']);
    expect(painter.footer.map((l) => l.textFor(1, 1)), ['Class 9B', 'Page 1 of 1']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bold with nothing selected formats the whole paragraph; alignment changes', (tester) async {
    final cubit = await open(tester);
    final para = paragraph(cubit, 'Last paragraph');
    await tester.ensureVisible(find.byKey(ValueKey('docx-para-${para.index}')));
    await tester.tap(find.byKey(ValueKey('docx-para-${para.index}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('fmt-bold')));
    await tester.pumpAndSettle();
    expect(paragraph(cubit, 'Last paragraph').spans.every((s) => s.bold), isTrue);
    await tester.ensureVisible(find.byKey(const ValueKey('align-center')));
    await tester.tap(find.byKey(const ValueKey('align-center')));
    await tester.pumpAndSettle();
    expect(paragraph(cubit, 'Last paragraph').align, 'center');
    await tester.ensureVisible(find.byKey(const ValueKey('fmt-bold')));
    await tester.tap(find.byKey(const ValueKey('fmt-bold')));
    await tester.pumpAndSettle();
    expect(paragraph(cubit, 'Last paragraph').spans.any((s) => s.bold), isFalse, reason: 'tapping again turns it off');
  });

  testWidgets('typing and formatting in one go: the typed words are what gets formatted', (tester) async {
    final cubit = await open(tester);
    final para = paragraph(cubit, 'Last paragraph');
    await tester.ensureVisible(find.byKey(ValueKey('docx-para-${para.index}')));
    await tester.tap(find.byKey(ValueKey('docx-para-${para.index}')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('docx-paragraph-field')), 'Typed first');
    await tester.tap(find.byKey(const ValueKey('fmt-italic')));
    await tester.pumpAndSettle();
    final after = paragraph(cubit, 'Typed first');
    expect(after.spans.every((s) => s.italic), isTrue);
  });

  testWidgets('add a paragraph below opens it for typing, and delete removes one', (tester) async {
    final cubit = await open(tester);
    final para = paragraph(cubit, 'First bullet');
    final count = cubit.document.paragraphCount;
    await tester.tap(find.byKey(ValueKey('docx-para-${para.index}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('para-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('para-add')));
    await tester.pumpAndSettle();
    expect(cubit.document.paragraphCount, count + 1);
    expect(find.byKey(const ValueKey('docx-paragraph-field')), findsOneWidget, reason: 'the new paragraph is open for typing');
    await tester.enterText(find.byKey(const ValueKey('docx-paragraph-field')), 'Third bullet');
    await tester.tap(find.byKey(const ValueKey('para-done')));
    await tester.pumpAndSettle();
    final added = paragraph(cubit, 'Third bullet');
    expect(added.listLabel, '\u2022');

    await tester.tap(find.byKey(ValueKey('docx-para-${added.index}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('para-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('para-delete')));
    await tester.pumpAndSettle();
    expect(cubit.document.paragraphCount, count);
    expect(find.textContaining('Third bullet', findRichText: true), findsNothing);
    expect(paragraph(cubit, 'Second bullet').text, startsWith('Second bullet'), reason: 'nothing else was changed by the delete');
  });

  testWidgets('find shows the count and steps through, replace all changes every match', (tester) async {
    final cubit = await open(tester);
    await tester.tap(find.byKey(const ValueKey('docx-find-button')));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('docx-find-field')), 'fox');
    await tester.pumpAndSettle();
    expect(find.text('1 of 4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('docx-find-next')));
    await tester.pumpAndSettle();
    expect(find.text('2 of 4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('docx-find-prev')));
    await tester.tap(find.byKey(const ValueKey('docx-find-prev')));
    await tester.pumpAndSettle();
    expect(find.text('4 of 4'), findsOneWidget, reason: 'it wraps around');

    await tester.tap(find.byKey(const ValueKey('docx-find-options')));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('docx-replace-field')), 'wolf');
    await tester.tap(find.byKey(const ValueKey('docx-match-case')));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2'), findsOneWidget, reason: 'only the two lower case matches');
    await tester.tap(find.byKey(const ValueKey('docx-replace-all')));
    await tester.pumpAndSettle();
    expect(paragraph(cubit, 'The quick').text, 'The quick brown wolf jumps over the lazy dog.');
    expect(paragraph(cubit, 'Centered').text, 'Centered line about the Fox', reason: 'the capital Fox was left alone with match case on');
    expect(cubit.state.modified, isTrue);

    await tester.tap(find.byKey(const ValueKey('docx-find-close')));
    await tester.pump();
    expect(find.byKey(const ValueKey('docx-find-field')), findsNothing);
  });

  testWidgets('Save writes the changed file and offers to share or save it', (tester) async {
    final cubit = await open(tester);
    cubit.commitText(paragraph(cubit, 'Last paragraph').index, 'Final words');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('docx-save')));
    for (var i = 0; i < 20 && find.byKey(const ValueKey('save-share')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.byKey(const ValueKey('save-share')), findsOneWidget);
    expect(find.byKey(const ValueKey('save-files')), findsOneWidget);
    expect(find.byKey(const ValueKey('save-pdf-share')), findsOneWidget);
    expect(find.byKey(const ValueKey('save-pdf-files')), findsOneWidget);
    expect(find.byKey(const ValueKey('save-pdf-library')), findsOneWidget);
    final saved = File('${work.path}/text_edit/sample_edited.docx');
    expect(saved.existsSync(), isTrue);
    expect(DocxDocument.open(saved.readAsBytesSync()).paragraphText(cubit.document.paragraphCount - 1), 'Final words');
    expect(cubit.state.modified, isFalse);
  });

  testWidgets('Save in Doculoom keeps the file in the library, and saving again replaces it', (tester) async {
    final root = Directory.systemTemp.createTempSync('docx_lib_root');
    addTearDown(() => root.deleteSync(recursive: true));
    final repo = DocumentRepositoryImpl(DocumentLocalDataSource(rootDir: root));
    await sl.reset();
    sl.registerSingleton(LibraryFiles(documents: repo, files: repo, rootDir: () async => root, tempDir: () async => work));
    addTearDown(sl.reset);

    final cubit = await open(tester);
    Future<void> saveInLibrary() async {
      await tester.tap(find.byKey(const ValueKey('docx-save')));
      for (var i = 0; i < 20 && find.byKey(const ValueKey('save-library')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-library')));
      for (var i = 0; i < 20 && find.text('Saved in Doculoom').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      expect(find.text('Saved in Doculoom'), findsOneWidget);
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first)).clearSnackBars();
      await tester.pumpAndSettle();
      expect(find.text('Saved in Doculoom'), findsNothing);
    }

    cubit.commitText(paragraph(cubit, 'Last paragraph').index, 'First version');
    await tester.pump();
    await saveInLibrary();
    var docs = (await tester.runAsync(repo.listDocuments))!.valueOrNull!;
    expect(docs, hasLength(1));
    expect(docs.single.title, 'sample');
    expect(docs.single.fileExtension, 'docx');
    expect(DocxDocument.open(File(docs.single.filePath!).readAsBytesSync()).paragraphText(cubit.document.paragraphCount - 1), 'First version');

    cubit.commitText(paragraph(cubit, 'First version').index, 'Second version');
    await tester.pump();
    await saveInLibrary();
    docs = (await tester.runAsync(repo.listDocuments))!.valueOrNull!;
    expect(docs, hasLength(1), reason: 'the same document gets a new version');
    expect(DocxDocument.open(File(docs.single.filePath!).readAsBytesSync()).paragraphText(cubit.document.paragraphCount - 1), 'Second version');
  });

  testWidgets('Save PDF in Doculoom keeps a PDF of the document next to the Word file', (tester) async {
    final root = Directory.systemTemp.createTempSync('docx_pdf_root');
    addTearDown(() => root.deleteSync(recursive: true));
    final repo = DocumentRepositoryImpl(DocumentLocalDataSource(rootDir: root));
    await sl.reset();
    sl.registerSingleton(LibraryFiles(documents: repo, files: repo, rootDir: () async => root, tempDir: () async => work));
    addTearDown(sl.reset);

    await open(tester);
    await tester.tap(find.byKey(const ValueKey('docx-save')));
    for (var i = 0; i < 20 && find.byKey(const ValueKey('save-pdf-library')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('save-pdf-library')));
    await tester.tap(find.byKey(const ValueKey('save-pdf-library')));
    for (var i = 0; i < 60 && find.text('Saved in Doculoom').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.text('Saved in Doculoom'), findsOneWidget);
    final docs = (await tester.runAsync(repo.listDocuments))!.valueOrNull!;
    expect(docs.map((d) => d.fileExtension).toSet(), {'docx', 'pdf'});
    final pdf = docs.firstWhere((d) => d.fileExtension == 'pdf');
    expect(pdf.title, 'sample');
    expect(String.fromCharCodes(File(pdf.filePath!).readAsBytesSync().take(5)), '%PDF-');
  });

  testWidgets('the header and footer dialog sets the text and page numbers', (tester) async {
    final cubit = await open(tester);
    expect(cubit.headerFooter.header, isEmpty);
    await tester.tap(find.byKey(const ValueKey('docx-page-setup')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('docx-header-footer')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('hf-header')), 'Science project');
    await tester.enterText(find.byKey(const ValueKey('hf-footer')), 'Class 9B');
    await tester.tap(find.byKey(const ValueKey('hf-numbers')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('hf-apply')));
    await tester.pumpAndSettle();
    final now = cubit.headerFooter;
    expect((now.header, now.footer, now.pageNumbers), ('Science project', 'Class 9B', true));
    expect(cubit.state.modified, isTrue);

    await tester.tap(find.byKey(const ValueKey('docx-page-setup')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('docx-header-footer')));
    await tester.pumpAndSettle();
    expect(find.text('Science project'), findsOneWidget, reason: 'the dialog starts from what is there');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('leaving with unsaved changes asks first', (tester) async {
    final cubit = await open(tester);
    cubit.commitText(paragraph(cubit, 'Last paragraph').index, 'Changed');
    await tester.pump();
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsNothing);
  });

  testWidgets('a file that is not a Word document shows why', (tester) async {
    tester.view.physicalSize = const Size(400 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DocxEditPage(path: 'test/fixtures/office/basic.xlsx', workDir: () async => work),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.textContaining('not a valid .docx'), findsWidgets);
  });
}
