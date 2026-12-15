import 'dart:io';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../app/di.dart';
import '../../../core/error/failures.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/feedback.dart';
import '../../export/domain/repositories/export_repository.dart';
import '../../documents/presentation/library_actions.dart';
import '../../documents/presentation/library_picker.dart';
import 'doc_template_store.dart';
import 'docx_builder.dart';
import 'docx_document.dart';
import 'docx_edit_cubit.dart';
import 'docx_page_setup.dart';
import 'docx_paper.dart';
import '../../../core/widgets/text.dart';
import '../../../core/i18n/tr.dart';

const _docxMime = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
const _pdfMime = 'application/pdf';

/// A small heading over a group of save choices.
class _SaveGroup extends StatelessWidget {
  const _SaveGroup(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.inkMuted, letterSpacing: 0.4),
      ),
    ),
  );
}

/// Shows a Word file as pages of text and lets the words, their look and the paragraphs be changed. Everything else in the file stays as it is.
class DocxEditPage extends StatelessWidget {
  const DocxEditPage({super.key, required this.path, this.libraryId, this.workDir = getTemporaryDirectory});
  final String path;

  /// Set when the file is one kept in the library; saving then puts the new version in its place.
  final String? libraryId;
  final Future<Directory> Function() workDir;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => DocxEditCubit(workDir: workDir)..open(path),
    child: _EditView(path: path, libraryId: libraryId),
  );
}

class _EditView extends StatefulWidget {
  const _EditView({required this.path, this.libraryId});
  final String path;
  final String? libraryId;

  @override
  State<_EditView> createState() => _EditViewState();
}

class _EditViewState extends State<_EditView> {
  final _paperCtl = DocxPaperController();
  final _paperKey = GlobalKey<DocxPaperState>();
  final _viewportKey = GlobalKey();
  final _scroll = ScrollController();
  final _pointers = <int, Offset>{};
  final _pinch = ValueNotifier<double>(1);
  double? _pinchStart;
  var _zoom = 1.0;
  final _findField = TextEditingController();
  final _replaceField = TextEditingController();
  final _findFocus = FocusNode();
  var _finding = false;
  var _replacing = false;
  late String? _libraryId = widget.libraryId;
  String? _pdfLibraryId;

  @override
  void dispose() {
    _findField.dispose();
    _replaceField.dispose();
    _findFocus.dispose();
    _paperCtl.dispose();
    _scroll.dispose();
    _pinch.dispose();
    super.dispose();
  }

  void _scrollTo(int paragraph) => _paperKey.currentState?.scrollTo(paragraph);

  /// Asks for a picture (from the phone or from Doculoom) and puts it in a paragraph below paragraph [index], or on the same line
  /// beside picture [beside] of that paragraph.
  Future<void> _addPicture(int index, {int? beside}) async {
    final cubit = context.read<DocxEditCubit>();
    _paperCtl.flush();
    try {
      final paths = await pickFilePaths(context, allowedExtensions: const ['jpg', 'jpeg', 'png']);
      if (paths.isEmpty || !mounted) return;
      final bytes = await File(paths.first).readAsBytes();
      final info = img.findDecoderForData(bytes)?.startDecode(bytes);
      if (info == null || !mounted) {
        if (mounted) showMessage(context, 'That picture could not be added.');
        return;
      }
      if (beside != null) {
        final at = cubit.addPictureBeside(index, beside, bytes, extension: p.extension(paths.first), pixelWidth: info.width, pixelHeight: info.height);
        if (at != null) _paperCtl.selectPicture(index, at);
        return;
      }
      final created = cubit.addPicture(index, bytes, extension: p.extension(paths.first), pixelWidth: info.width, pixelHeight: info.height);
      _paperCtl.selectPicture(created, 0);
    } catch (_) {
      if (mounted) showMessage(context, 'That picture could not be added.');
    }
  }

  double _spread() {
    final points = _pointers.values.toList();
    return points.length < 2 ? 0 : (points[0] - points[1]).distance;
  }

  Future<void> _save() async {
    final cubit = context.read<DocxEditCubit>();
    _paperCtl.flush();
    final path = await cubit.export();
    if (path == null || !mounted) return;
    final name = cubit.fileName;
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Your changes are in this copy'),
              ),
              const _SaveGroup('As a Word file'),
              ListTile(
                key: const ValueKey('save-library'),
                leading: const Icon(AppIcons.library),
                title: const Text('Save in Doculoom'),
                subtitle: const Text('Keep it with your documents to open or use again'),
                onTap: () => Navigator.pop(context, 'library'),
              ),
              ListTile(
                key: const ValueKey('save-share'),
                leading: const Icon(AppIcons.share),
                title: const Text('Share'),
                onTap: () => Navigator.pop(context, 'share'),
              ),
              ListTile(
                key: const ValueKey('save-files'),
                leading: const Icon(AppIcons.storage),
                title: const Text('Save to Files'),
                onTap: () => Navigator.pop(context, 'save'),
              ),
              const _SaveGroup('As a PDF'),
              ListTile(
                key: const ValueKey('save-pdf-share'),
                leading: const Icon(AppIcons.share),
                title: const Text('Share as PDF'),
                subtitle: const Text('Anyone can open it and the pages look the same'),
                onTap: () => Navigator.pop(context, 'pdf-share'),
              ),
              ListTile(
                key: const ValueKey('save-pdf-files'),
                leading: const Icon(AppIcons.pdf),
                title: const Text('Save PDF to Files'),
                onTap: () => Navigator.pop(context, 'pdf-files'),
              ),
              ListTile(
                key: const ValueKey('save-pdf-library'),
                leading: const Icon(AppIcons.library),
                title: const Text('Save PDF in Doculoom'),
                onTap: () => Navigator.pop(context, 'pdf-library'),
              ),
              const Divider(height: 1),
              ListTile(
                key: const ValueKey('save-template'),
                leading: const Icon(AppIcons.tplBlank),
                title: const Text('Save as my template'),
                subtitle: const Text('Start new documents from this one'),
                onTap: () => Navigator.pop(context, 'template'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice.startsWith('pdf-')) {
      await _savePdf(cubit, path, choice);
      return;
    }
    if (choice == 'template') {
      try {
        await const DocTemplateStore().save(path, cubit.name);
        if (mounted) showMessage(context, 'Saved. Find it under My templates when you start a new document.');
      } catch (_) {
        if (mounted) showFailure(context, const ExportFailure('The template could not be saved.'));
      }
      return;
    }
    if (choice == 'library') {
      _libraryId = await saveToLibrary(context, path: path, title: cubit.name, existingId: _libraryId) ?? _libraryId;
      return;
    }
    _libraryId = await saveToLibrary(context, path: path, title: cubit.name, existingId: _libraryId, announce: false) ?? _libraryId;
    if (!mounted) return;
    if (choice == 'share') {
      final failure = (await sl<ShareService>().shareFile(path: path, mimeType: _docxMime, subject: name)).failureOrNull;
      if (failure != null && mounted) showFailure(context, failure);
    } else {
      final result = await sl<SaveService>().saveToFiles(sourcePath: path, fileName: name, mimeType: _docxMime);
      if (!mounted) return;
      final failure = result.failureOrNull;
      if (failure != null) {
        showFailure(context, failure);
      } else if (result.valueOrNull == true) {
        showMessage(context, 'Saved');
      }
    }
  }

  /// Makes a PDF of the document and shares it, saves it to Files or keeps it in the library. The Word file is kept in the library too, as
  /// it is when it is shared, so nothing is lost when the editor is closed.
  Future<void> _savePdf(DocxEditCubit cubit, String docxPath, String choice) async {
    _libraryId = await saveToLibrary(context, path: docxPath, title: cubit.name, existingId: _libraryId, announce: false) ?? _libraryId;
    if (!mounted) return;
    final pdf = await cubit.exportPdf();
    if (pdf == null || !mounted) return;
    final name = cubit.pdfFileName;
    if (choice == 'pdf-library') {
      _pdfLibraryId = await saveToLibrary(context, path: pdf, title: cubit.name, existingId: _pdfLibraryId) ?? _pdfLibraryId;
    } else if (choice == 'pdf-share') {
      final failure = (await sl<ShareService>().shareFile(path: pdf, mimeType: _pdfMime, subject: name)).failureOrNull;
      if (failure != null && mounted) showFailure(context, failure);
    } else {
      final result = await sl<SaveService>().saveToFiles(sourcePath: pdf, fileName: name, mimeType: _pdfMime);
      if (!mounted) return;
      final failure = result.failureOrNull;
      if (failure != null) {
        showFailure(context, failure);
      } else if (result.valueOrNull == true) {
        showMessage(context, 'Saved');
      }
    }
  }

  Future<void> _pageSetup() async {
    final cubit = context.read<DocxEditCubit>();
    _paperCtl.flush();
    final result = await showPageSetup(context, cubit.pageLayout);
    if (result == null || !mounted) return;
    final layout = result.layout;
    if (layout != null) cubit.setPageLayout(layout);
    if (result.headerFooter) await _headerFooter();
  }

  Future<void> _headerFooter() async {
    final cubit = context.read<DocxEditCubit>();
    _paperCtl.flush();
    final result = await showDialog<({String header, String footer, bool numbers})>(
      context: context,
      builder: (_) => _HeaderFooterDialog(initial: cubit.headerFooter),
    );
    if (result != null && mounted) {
      cubit.setHeaderFooter(header: result.header, footer: result.footer, pageNumbers: result.numbers, pageWord: tr('Page'), ofWord: tr('of'));
    }
  }

  void _openFind() {
    setState(() => _finding = true);
    _findFocus.requestFocus();
  }

  void _closeFind() {
    _findField.clear();
    context.read<DocxEditCubit>().endFind();
    _findFocus.unfocus();
    setState(() {
      _finding = false;
      _replacing = false;
    });
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave without saving?'),
        content: const Text('Your changes to this document have not been saved.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep editing')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DocxEditCubit, DocxEditState>(
      listenWhen: (a, b) => a.failure != b.failure || a.notice != b.notice || a.current != b.current || a.query != b.query || a.loading != b.loading,
      listener: (context, state) {
        if (state.failure != null) showFailure(context, state.failure!);
        if (state.notice != null) showMessage(context, state.notice!);
        if (state.current >= 0 && state.current < state.matches.length) _scrollTo(state.matches[state.current].paragraph);
        // A blank document opens with the cursor on its first line and the keyboard up.
        final only = state.blocks.length == 1 ? state.blocks.first : null;
        if (!state.loading && only is ParaBlock && only.text.isEmpty && only.pictures.isEmpty && _paperCtl.focused == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _paperCtl.focused == null) _paperCtl.focus(only.index);
          });
        }
      },
      builder: (context, state) {
        final cubit = context.read<DocxEditCubit>();
        return PopScope(
          canPop: !state.modified,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            if (await _confirmLeave() && context.mounted) context.pop();
          },
          child: Scaffold(
            backgroundColor: const Color(0xFFE9EDF3),
            appBar: AppBar(
              title: Text(p.basename(widget.path), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
              actions: [
                IconButton(
                  key: const ValueKey('docx-undo'),
                  tooltip: tr('Undo'),
                  icon: const Icon(AppIcons.markUndo),
                  onPressed: state.canUndo
                      ? () {
                          _paperCtl.flush();
                          cubit.undo();
                        }
                      : null,
                ),
                IconButton(
                  key: const ValueKey('docx-redo'),
                  tooltip: tr('Redo'),
                  icon: const Icon(AppIcons.markRedo),
                  onPressed: state.canRedo
                      ? () {
                          _paperCtl.flush();
                          cubit.redo();
                        }
                      : null,
                ),
                IconButton(
                  key: const ValueKey('docx-zoom'),
                  tooltip: tr('Zoom'),
                  icon: Icon(_zoom > 1 ? Icons.zoom_out : Icons.zoom_in),
                  onPressed: state.loading ? null : () => setState(() => _zoom = _zoom < 1.4 ? 1.6 : (_zoom < 2 ? 2.4 : 1.0)),
                ),
                IconButton(
                  key: const ValueKey('docx-find-button'),
                  tooltip: tr('Find and replace'),
                  icon: const Icon(AppIcons.search),
                  onPressed: state.loading ? null : (_finding ? _closeFind : _openFind),
                ),
                IconButton(
                  key: const ValueKey('docx-page-setup'),
                  tooltip: tr('Page setup'),
                  icon: const Icon(Icons.crop_portrait),
                  onPressed: state.loading ? null : _pageSetup,
                ),
                TextButton(
                  key: const ValueKey('docx-save'),
                  onPressed: state.loading || state.busy ? null : _save,
                  child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            body: Stack(
              children: [
                Column(
                  children: [
                    if (_finding) _findBar(state, cubit),
                    Expanded(child: _content(state)),
                    _FormatBar(paper: _paperCtl, onPicture: _addPicture),
                  ],
                ),
                BusyOverlay(visible: state.busy, label: 'Saving'),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _findBar(DocxEditState state, DocxEditCubit cubit) {
    final status = state.query.isEmpty ? '' : (state.matches.isEmpty ? 'None' : '${state.current + 1} of ${state.matches.length}');
    return Material(
      color: Colors.white,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, 6, AppSpacing.xs, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('docx-find-field'),
                    controller: _findField,
                    focusNode: _findFocus,
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => cubit.find(v),
                    onSubmitted: (_) {
                      cubit.step(1);
                      _findFocus.requestFocus();
                    },
                    decoration: InputDecoration(hintText: tr('Find'), isDense: true, prefixIcon: Icon(AppIcons.search, size: 18)),
                  ),
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 40),
                  child: Center(
                    child: Text(
                      status,
                      key: const ValueKey('docx-find-count'),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.inkMuted),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('docx-find-prev'),
                  visualDensity: VisualDensity.compact,
                  tooltip: tr('Previous'),
                  onPressed: state.matches.isEmpty ? null : () => cubit.step(-1),
                  icon: const Icon(AppIcons.expandLess),
                ),
                IconButton(
                  key: const ValueKey('docx-find-next'),
                  visualDensity: VisualDensity.compact,
                  tooltip: tr('Next'),
                  onPressed: state.matches.isEmpty ? null : () => cubit.step(1),
                  icon: const Icon(AppIcons.expandMore),
                ),
                IconButton(
                  key: const ValueKey('docx-find-options'),
                  visualDensity: VisualDensity.compact,
                  tooltip: tr('Replace'),
                  onPressed: () => setState(() => _replacing = !_replacing),
                  icon: Icon(AppIcons.edit, color: _replacing ? AppColors.primary : null),
                ),
                IconButton(
                  key: const ValueKey('docx-find-close'),
                  visualDensity: VisualDensity.compact,
                  tooltip: tr('Close'),
                  onPressed: _closeFind,
                  icon: const Icon(AppIcons.close),
                ),
              ],
            ),
            if (_replacing)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 6, end: AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('docx-replace-field'),
                        controller: _replaceField,
                        decoration: InputDecoration(hintText: tr('Replace with'), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      key: const ValueKey('docx-match-case'),
                      label: const Text('Aa'),
                      selected: state.matchCase,
                      onSelected: (v) => cubit.find(_findField.text, matchCase: v),
                      visualDensity: VisualDensity.compact,
                    ),
                    TextButton(
                      key: const ValueKey('docx-replace-one'),
                      onPressed: state.matches.isEmpty
                          ? null
                          : () {
                              _paperCtl.flush();
                              cubit.replaceCurrent(_replaceField.text);
                            },
                      child: const Text('Replace'),
                    ),
                    FilledButton(
                      key: const ValueKey('docx-replace-all'),
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                      onPressed: state.matches.isEmpty
                          ? null
                          : () {
                              _paperCtl.flush();
                              final n = cubit.replaceAll(_replaceField.text);
                              showMessage(context, n == 1 ? 'Replaced 1 match' : 'Replaced $n matches');
                            },
                      child: const Text('All'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _content(DocxEditState state) {
    if (state.loading) return const Center(child: CircularProgressIndicator());
    if (state.blocks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            state.failure?.message ?? 'This document has no text.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.inkMuted),
          ),
        ),
      );
    }
    final cubit = context.read<DocxEditCubit>();
    final layout = cubit.pageLayout;
    final headerFooter = cubit.headerFooterLines;
    return LayoutBuilder(
      builder: (context, c) {
        const gutter = 8.0;
        // The page is drawn as wide as the screen and scaled up by the zoom, so it reads like the page seen on a computer.
        final k = (c.maxWidth - gutter * 2) / layout.widthPt * _zoom;
        final paper = SizedBox(
          key: const ValueKey('docx-paper'),
          width: layout.widthPt * k,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
            child: DocxPaper(
              key: _paperKey,
              blocks: state.blocks,
              layout: layout,
              headerLines: headerFooter.header,
              footerLines: headerFooter.footer,
              scale: k,
              controller: _paperCtl,
              scroll: _scroll,
              viewportKey: _viewportKey,
              matches: state.matches,
              current: state.current,
              imageBytes: cubit.document.imageBytes,
            ),
          ),
        );
        return KeyedSubtree(
          key: _viewportKey,
          child: Listener(
            onPointerDown: (e) {
              _pointers[e.pointer] = e.position;
              if (_pointers.length == 2) _pinchStart = _spread();
            },
            onPointerMove: (e) {
              if (!_pointers.containsKey(e.pointer)) return;
              _pointers[e.pointer] = e.position;
              final start = _pinchStart;
              if (_pointers.length == 2 && start != null && start > 0) _pinch.value = (_spread() / start).clamp(0.5, 4.0);
            },
            onPointerUp: _pointerGone,
            onPointerCancel: _pointerGone,
            child: SingleChildScrollView(
              controller: _scroll,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: c.maxWidth),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(gutter),
                      child: Column(
                        children: [
                          ValueListenableBuilder<double>(
                            valueListenable: _pinch,
                            builder: (_, f, child) => Transform.scale(scale: f, alignment: Alignment.topCenter, child: child),
                            child: paper,
                          ),
                          const SizedBox(height: 160),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Two fingers pulled apart or together change the zoom once they are lifted.
  void _pointerGone(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.length < 2 && _pinchStart != null) {
      _pinchStart = null;
      final factor = _pinch.value;
      _pinch.value = 1;
      setState(() => _zoom = (_zoom * factor).clamp(1.0, 3.0));
    }
  }
}

const _textColors = <int>[
  0xFF000000,
  0xFF424242,
  0xFFC62828,
  0xFFEF6C00,
  0xFFF9A825,
  0xFF2E7D32,
  0xFF00838F,
  0xFF1565C0,
  0xFF4527A0,
  0xFFAD1457,
  0xFF6D4C41,
  0xFF757575,
];

const _sizes = [8.0, 9.0, 10.0, 11.0, 12.0, 14.0, 16.0, 18.0, 20.0, 24.0, 28.0, 36.0];

/// Fonts offered in the picker; Word and other readers show them as named.
const docxFonts = ['Calibri', 'Arial', 'Times New Roman', 'Cambria', 'Georgia', 'Verdana', 'Tahoma', 'Trebuchet MS', 'Courier New', 'Consolas'];

ParaBlock? _paraBlockOf(List<DocBlock> blocks, int index) {
  for (final b in blocks) {
    if (b is ParaBlock && b.index == index) return b;
    if (b is TableBlock) {
      for (final row in b.rows) {
        for (final cell in row) {
          final found = _paraBlockOf(cell, index);
          if (found != null) return found;
        }
      }
    }
  }
  return null;
}

/// The tools above the keyboard: the look of the words being typed and of the paragraph around them, or what can be done to a chosen picture.
class _FormatBar extends StatelessWidget {
  const _FormatBar({required this.paper, required this.onPicture});
  final DocxPaperController paper;
  final Future<void> Function(int index, {int? beside}) onPicture;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([paper, if (paper.text != null) paper.text!]),
    builder: (context, _) {
      final cubit = context.read<DocxEditCubit>();
      Widget? bar;
      if (paper.picture != null) {
        bar = _pictureBar(context, cubit);
      } else if (paper.focused != null && paper.text != null && paper.focused! < cubit.document.paragraphCount) {
        bar = _textBar(context, cubit);
      }
      if (bar == null) return const SizedBox.shrink();
      return Material(
        key: const ValueKey('docx-format-bar'),
        elevation: 8,
        color: Colors.white,
        child: SafeArea(top: false, child: ExcludeFocus(child: bar)),
      );
    },
  );

  Widget _pictureBar(BuildContext context, DocxEditCubit cubit) {
    final sel = paper.picture!;
    final block = _paraBlockOf(cubit.state.blocks, sel.para);
    if (block == null || sel.ordinal >= block.pictures.length) return const SizedBox.shrink();
    final pic = block.pictures[sel.ordinal];
    Widget align(String name, IconData icon) => IconButton(
      key: ValueKey('pic-align-$name'),
      tooltip: 'Align $name',
      style: IconButton.styleFrom(
        backgroundColor: block.align == name ? AppColors.primarySoft : null,
        foregroundColor: block.align == name ? AppColors.primary : AppColors.ink,
      ),
      icon: Icon(icon, size: 20),
      onPressed: () => cubit.setAlign(sel.para, name),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: IconButtonTheme(
                data: IconButtonThemeData(style: IconButton.styleFrom(visualDensity: VisualDensity.compact)),
                child: Row(
                  children: [
                    align('left', AppIcons.alignLeft),
                    align('center', AppIcons.alignCenter),
                    align('right', AppIcons.alignRight),
                    IconButton(
                      key: const ValueKey('pic-smaller'),
                      tooltip: tr('Smaller'),
                      icon: const Icon(Icons.remove_circle_outline, size: 22),
                      onPressed: () => cubit.resizePicture(sel.para, sel.ordinal, pic.widthPt * 0.85),
                    ),
                    IconButton(
                      key: const ValueKey('pic-larger'),
                      tooltip: tr('Larger'),
                      icon: const Icon(Icons.add_circle_outline, size: 22),
                      onPressed: () => cubit.resizePicture(sel.para, sel.ordinal, pic.widthPt * 1.15),
                    ),
                    IconButton(
                      key: const ValueKey('pic-beside'),
                      tooltip: tr('Add picture beside'),
                      icon: const Icon(Icons.view_column_outlined, size: 22),
                      onPressed: () => onPicture(sel.para, beside: sel.ordinal),
                    ),
                    IconButton(
                      key: const ValueKey('pic-delete'),
                      tooltip: tr('Delete'),
                      color: AppColors.danger,
                      icon: const Icon(AppIcons.delete, size: 20),
                      onPressed: () {
                        cubit.deletePicture(sel.para, sel.ordinal);
                        paper.release();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          FilledButton(
            key: const ValueKey('pic-done'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 14)),
            onPressed: paper.clearPicture,
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _textBar(BuildContext context, DocxEditCubit cubit) {
    final index = paper.focused!;
    final ctl = paper.text!;
    final modelLength = cubit.paragraphText(index).length;
    final fmt = cubit.formatOf(index, ctl.start.clamp(0, modelLength), ctl.end.clamp(0, modelLength));
    // The words typed so far go into the document first, so the look is applied to the text that is shown.
    void apply(FormatChange change) {
      paper.flush();
      cubit.format(index, ctl.start, ctl.end, change);
    }

    void paragraph(void Function() change) {
      paper.flush();
      change();
    }

    Widget toggle(Key key, IconData icon, String tip, bool? on, FormatChange Function(bool) change) => IconButton(
      key: key,
      tooltip: tip,
      isSelected: on == true,
      style: IconButton.styleFrom(backgroundColor: on == true ? AppColors.primarySoft : null, foregroundColor: on == true ? AppColors.primary : AppColors.ink),
      icon: Icon(icon, size: 20),
      onPressed: () => apply(change(on != true)),
    );
    final list = cubit.listOf(index);
    Widget listButton(String key, IconData icon, String tip, DocList kind) => IconButton(
      key: ValueKey(key),
      tooltip: tr(tip),
      style: IconButton.styleFrom(
        backgroundColor: list == kind ? AppColors.primarySoft : null,
        foregroundColor: list == kind ? AppColors.primary : AppColors.ink,
      ),
      icon: Icon(icon, size: 20),
      onPressed: () => paragraph(() => cubit.setList(index, list == kind ? DocList.none : kind)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.sm, 4, AppSpacing.sm, 0),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final s in const [
                        (DocStyle.normal, 'Normal'),
                        (DocStyle.title, 'Title'),
                        (DocStyle.heading1, 'Heading 1'),
                        (DocStyle.heading2, 'Heading 2'),
                        (DocStyle.heading3, 'Heading 3'),
                      ])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            key: ValueKey('style-${s.$1.id}'),
                            label: Text(s.$2),
                            selected: cubit.styleOf(index) == s.$1,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => paragraph(() => cubit.setStyle(index, s.$1)),
                          ),
                        ),
                      listButton('list-bullet', AppIcons.listBullet, 'Bullet list', DocList.bullet),
                      listButton('list-number', AppIcons.listNumbered, 'Numbered list', DocList.number),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                key: const ValueKey('para-more'),
                tooltip: tr('More'),
                icon: const Icon(Icons.more_vert),
                onSelected: (v) {
                  switch (v) {
                    case 'add':
                      paper.flush();
                      paper.focus(cubit.addAfter(index), commit: false);
                    case 'pagebreak':
                      paper.flush();
                      paper.focus(cubit.addPageBreak(index), commit: false);
                    case 'picture':
                      onPicture(index);
                    case 'delete':
                      cubit.delete(index);
                      paper.release();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    key: const ValueKey('para-add'),
                    value: 'add',
                    child: Row(children: [const Icon(AppIcons.add, size: 18), const SizedBox(width: 10), const Text('Add below')]),
                  ),
                  PopupMenuItem(
                    key: const ValueKey('para-pagebreak'),
                    value: 'pagebreak',
                    child: Row(children: [const Icon(Icons.insert_page_break_outlined, size: 18), const SizedBox(width: 10), const Text('Page break')]),
                  ),
                  PopupMenuItem(
                    key: const ValueKey('para-picture'),
                    value: 'picture',
                    child: Row(children: [const Icon(AppIcons.gallery, size: 18), const SizedBox(width: 10), const Text('Picture below')]),
                  ),
                  PopupMenuItem(
                    key: const ValueKey('para-delete'),
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(AppIcons.delete, size: 18, color: AppColors.danger),
                        const SizedBox(width: 10),
                        Text('Delete', style: const TextStyle(color: AppColors.danger)),
                      ],
                    ),
                  ),
                ],
              ),
              FilledButton(
                key: const ValueKey('para-done'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () {
                  paper.blur();
                  FocusManager.instance.primaryFocus?.unfocus();
                },
                child: const Text('Done'),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Row(
            children: [
              toggle(const ValueKey('fmt-bold'), AppIcons.bold, 'Bold', fmt.bold, (on) => FormatChange(bold: on)),
              toggle(const ValueKey('fmt-italic'), AppIcons.italic, 'Italic', fmt.italic, (on) => FormatChange(italic: on)),
              toggle(const ValueKey('fmt-underline'), AppIcons.underline, 'Underline', fmt.underline, (on) => FormatChange(underline: on)),
              PopupMenuButton<String>(
                key: const ValueKey('fmt-font'),
                tooltip: tr('Font'),
                onSelected: (v) => apply(FormatChange(font: v)),
                itemBuilder: (_) => [
                  for (final f in docxFonts)
                    PopupMenuItem(
                      value: f,
                      child: Text(
                        f,
                        style: TextStyle(fontFamily: docxPreviewFamily(f), fontWeight: fmt.font == f ? FontWeight.w800 : FontWeight.w400),
                      ),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  child: Row(
                    children: [
                      const Icon(Icons.font_download_outlined, size: 20),
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 90),
                        child: Text(fmt.font ?? '-', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<double>(
                key: const ValueKey('fmt-size'),
                tooltip: tr('Text size'),
                onSelected: (v) => apply(FormatChange(sizePt: v)),
                itemBuilder: (_) => [for (final s in _sizes) PopupMenuItem(value: s, child: Text('${s.round()}'))],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  child: Row(
                    children: [const Icon(AppIcons.fontSize, size: 20), const SizedBox(width: 4), Text(fmt.sizePt == null ? '-' : '${fmt.sizePt!.round()}')],
                  ),
                ),
              ),
              PopupMenuButton<int>(
                key: const ValueKey('fmt-color'),
                tooltip: tr('Text colour'),
                onSelected: (v) => apply(v == -1 ? const FormatChange(clearColor: true) : FormatChange(color: v)),
                itemBuilder: (_) => [
                  const PopupMenuItem<int>(value: -1, child: Text('Automatic')),
                  for (final c in _textColors)
                    PopupMenuItem<int>(
                      value: c,
                      child: Row(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle),
                          ),
                        ],
                      ),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  child: Icon(AppIcons.textColor, size: 20, color: fmt.color == null ? AppColors.ink : Color(fmt.color!)),
                ),
              ),
              for (final a in const [('left', AppIcons.alignLeft), ('center', AppIcons.alignCenter), ('right', AppIcons.alignRight)])
                IconButton(
                  key: ValueKey('align-${a.$1}'),
                  tooltip: 'Align ${a.$1}',
                  style: IconButton.styleFrom(
                    backgroundColor: fmt.align == a.$1 ? AppColors.primarySoft : null,
                    foregroundColor: fmt.align == a.$1 ? AppColors.primary : AppColors.ink,
                  ),
                  icon: Icon(a.$2, size: 20),
                  onPressed: () => paragraph(() => cubit.setAlign(index, a.$1)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Asks for the text at the top and bottom of every page and whether pages are numbered.
class _HeaderFooterDialog extends StatefulWidget {
  const _HeaderFooterDialog({required this.initial});
  final ({String header, String footer, bool pageNumbers}) initial;

  @override
  State<_HeaderFooterDialog> createState() => _HeaderFooterDialogState();
}

class _HeaderFooterDialogState extends State<_HeaderFooterDialog> {
  late final _header = TextEditingController(text: widget.initial.header);
  late final _footer = TextEditingController(text: widget.initial.footer);
  late var _numbers = widget.initial.pageNumbers;

  @override
  void dispose() {
    _header.dispose();
    _footer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Header and footer'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('hf-header'),
            controller: _header,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: tr('Top of every page')),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('hf-footer'),
            controller: _footer,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: tr('Bottom of every page')),
          ),
          CheckboxListTile(
            key: const ValueKey('hf-numbers'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _numbers,
            onChanged: (v) => setState(() => _numbers = v ?? false),
            title: const Text('Page numbers at the bottom'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        key: const ValueKey('hf-apply'),
        onPressed: () => Navigator.pop(context, (header: _header.text, footer: _footer.text, numbers: _numbers)),
        child: const Text('Apply'),
      ),
    ],
  );
}
