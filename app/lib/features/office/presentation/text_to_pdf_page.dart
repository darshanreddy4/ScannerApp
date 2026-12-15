import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../app/di.dart';
import '../../../core/error/failures.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/region.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/text.dart';
import '../../documents/presentation/library_actions.dart';
import '../../documents/presentation/library_picker.dart';
import '../../export/domain/repositories/export_repository.dart';
import '../convert/text_pdf.dart';

const maxTextFileBytes = 5 * 1024 * 1024;

Future<Uint8List> _bundleAsset(String path) async => (await rootBundle.load(path)).buffer.asUint8List();

/// Turns typed, pasted or opened text into a PDF to share or keep.
class TextToPdfPage extends StatefulWidget {
  const TextToPdfPage({super.key, this.loadAsset = _bundleAsset, this.workDir = getTemporaryDirectory});

  final Future<Uint8List> Function(String asset) loadAsset;
  final Future<Directory> Function() workDir;

  @override
  State<TextToPdfPage> createState() => _TextToPdfPageState();
}

class _TextToPdfPageState extends State<TextToPdfPage> {
  final _text = TextEditingController();
  late var _letter = Region.toolRegion == ToolRegion.usa;
  var _size = 12.0;
  var _busy = false;
  String? _pdf;
  String? _libraryId;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _name {
    final first = _text.text.split('\n').map((l) => l.trim()).firstWhere((l) => l.isNotEmpty, orElse: () => '');
    final safe = first.replaceAll(RegExp(r'[\\/:*?"<>|\u0000-\u001F]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (safe.isEmpty) return 'Notes';
    return safe.length > 40 ? safe.substring(0, 40).trim() : safe;
  }

  Future<void> _open() async {
    try {
      final picked = await pickFilePaths(context, allowedExtensions: const ['txt', 'md']);
      if (picked.isEmpty || !mounted) return;
      final file = File(picked.first);
      if (await file.length() > maxTextFileBytes) {
        if (mounted) showFailure(context, const ImportFailure('This text file is too large (over 5 MB).'));
        return;
      }
      final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
      if (!mounted) return;
      setState(() {
        _text.text = text.startsWith('\uFEFF') ? text.substring(1) : text;
        _pdf = null;
      });
    } catch (_) {
      if (mounted) showFailure(context, const PermissionFailure('The file picker is unavailable.'));
    }
  }

  Future<void> _make() async {
    if (_busy || _text.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final name = _name;
      final data = await textToPdf(_text.text, loadAsset: widget.loadAsset, letter: _letter, fontSize: _size, title: name);
      final dir = await Directory(p.join((await widget.workDir()).path, 'text_pdf')).create(recursive: true);
      final path = p.join(dir.path, '$name.pdf');
      await File(path).writeAsBytes(data, flush: true);
      if (mounted) setState(() => _pdf = path);
    } catch (e) {
      if (mounted) showFailure(context, ExportFailure('The PDF could not be made.', cause: e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(String path) async {
    final failure = (await sl<ShareService>().shareFile(path: path, mimeType: 'application/pdf', subject: p.basename(path))).failureOrNull;
    if (failure != null && mounted) showFailure(context, failure);
  }

  Future<void> _saveToFiles(String path) async {
    final result = await sl<SaveService>().saveToFiles(sourcePath: path, fileName: p.basename(path), mimeType: 'application/pdf');
    if (!mounted) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      showFailure(context, failure);
    } else if (result.valueOrNull == true) {
      showMessage(context, 'Saved');
    }
  }

  Future<void> _keep(String path) async {
    _libraryId = await saveToLibrary(context, path: path, title: p.basenameWithoutExtension(path), existingId: _libraryId) ?? _libraryId;
  }

  @override
  Widget build(BuildContext context) {
    final pdf = _pdf;
    return Scaffold(
      appBar: AppBar(title: const Text('Text to PDF')),
      body: SafeArea(
        child: ListView(
          padding: contentPadding(context, base: AppSpacing.md, maxWidth: 640),
          children: [
            TextField(
              key: const ValueKey('text-pdf-field'),
              controller: _text,
              minLines: 8,
              maxLines: 14,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() => _pdf = null),
              decoration: const InputDecoration(hintText: 'Type or paste your text here'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('text-pdf-open'),
                onPressed: _busy ? null : _open,
                icon: const Icon(AppIcons.importFile, size: 18),
                label: const Text('Open a text file'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text('Page size', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                ChoiceChip(label: const Text('A4'), selected: !_letter, onSelected: (_) => setState(() => _letter = false)),
                ChoiceChip(label: const Text('Letter'), selected: _letter, onSelected: (_) => setState(() => _letter = true)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            const Text('Text size', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final (label, size) in const [('Small', 10.0), ('Medium', 12.0), ('Large', 14.0)])
                  ChoiceChip(label: Text(label), selected: _size == size, onSelected: (_) => setState(() => _size = size)),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            ListenableBuilder(
              listenable: _text,
              builder: (_, _) => FilledButton.icon(
                key: const ValueKey('text-pdf-make'),
                onPressed: _busy || _text.text.trim().isEmpty ? null : _make,
                icon: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(AppIcons.pdf, size: 18),
                label: Text(_busy ? 'Making the PDF' : 'Create PDF'),
              ),
            ),
            if (pdf != null) ...[
              const SizedBox(height: AppSpacing.md),
              Card(
                key: const ValueKey('text-pdf-result'),
                margin: EdgeInsets.zero,
                color: AppColors.primarySoft,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Your PDF is ready', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: AppSpacing.xs),
                      Text('${p.basename(pdf)}  (${formatBytes(File(pdf).lengthSync())})', style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          FilledButton.icon(
                            key: const ValueKey('text-pdf-share'),
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                            onPressed: () => _share(pdf),
                            icon: const Icon(AppIcons.share, size: 18),
                            label: const Text('Share'),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('text-pdf-files'),
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                            onPressed: () => _saveToFiles(pdf),
                            icon: const Icon(AppIcons.storage, size: 18),
                            label: const Text('Save to Files'),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('text-pdf-library'),
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                            onPressed: () => _keep(pdf),
                            icon: const Icon(AppIcons.library, size: 18),
                            label: const Text('Save in Doculoom'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
