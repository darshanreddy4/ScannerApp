import 'package:flutter/material.dart' hide Text;
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/text.dart';
import '../../importer/domain/importer.dart';
import '../../scanner/presentation/add_content.dart';
import '../../text_edit/docx/new_document_sheet.dart';

class _Tool {
  const _Tool(this.icon, this.color, this.title, this.open);
  final IconData icon;
  final Color color;
  final String title;

  /// Opens the tool above the tour, so Back comes home to it.
  final void Function(BuildContext context) open;
}

class _Slide {
  const _Slide({required this.icon, required this.title, required this.body, required this.from, required this.to, required this.tools});
  final IconData icon;
  final String title;
  final String body;
  final Color from;
  final Color to;
  final List<_Tool> tools;
}

final _slides = [
  _Slide(
    icon: AppIcons.scan,
    title: 'Fix photos and sign PDFs',
    body: 'Passport photos in the right size, smaller files and your signature on any page.',
    from: const Color(0xFF2563EB),
    to: const Color(0xFF7C3AED),
    tools: [
      _Tool(AppIcons.idPhoto, const Color(0xFF0284C7), 'Passport and ID photos', (c) => c.push('/passport-photo')),
      _Tool(AppIcons.pdfCompress, const Color(0xFF16A34A), 'Compress PDF', (c) => c.push('/compress-pdf')),
      _Tool(AppIcons.signature, const Color(0xFF0D9488), 'Signature', (c) => c.push('/signature')),
      _Tool(AppIcons.formFill, const Color(0xFF2563EB), 'Fill a PDF form', (c) => c.push('/pdf-form')),
    ],
  ),
  _Slide(
    icon: AppIcons.merge,
    title: 'Merge, edit and compare PDFs',
    body: 'Combine files, change pages and see what changed between two versions.',
    from: const Color(0xFFF97316),
    to: const Color(0xFFE11D48),
    tools: [
      _Tool(AppIcons.combine, const Color(0xFFF97316), 'Combine files', (c) => startCombineFiles(c)),
      _Tool(AppIcons.edit, const Color(0xFFE5322D), 'Edit a PDF', (c) => startImportFile(c, ImportKind.pdf)),
      _Tool(AppIcons.fileDiff, const Color(0xFF7C3AED), 'Compare two PDFs', (c) => c.push('/compare-pdf')),
      _Tool(AppIcons.lock, const Color(0xFF4F46E5), 'Lock or unlock PDF', (c) => c.push('/pdf-password')),
    ],
  ),
  _Slide(
    icon: AppIcons.docx,
    title: 'Word, Excel and PowerPoint',
    body: 'Make and edit office files on your phone, with no extra apps.',
    from: const Color(0xFF16A34A),
    to: const Color(0xFF0891B2),
    tools: [
      _Tool(AppIcons.newDocument, const Color(0xFF2B579A), 'New Word document', (c) => startNewDocument(c)),
      _Tool(AppIcons.docx, const Color(0xFF1C7ED6), 'Edit a Word file', (c) => startImportFile(c, ImportKind.docx)),
      _Tool(AppIcons.sheet, const Color(0xFF107C41), 'Spreadsheets (Excel and CSV)', (c) => c.push('/office-sheets')),
      _Tool(AppIcons.slides, const Color(0xFFD24726), 'Presentations (PowerPoint)', (c) => c.push('/office-slides')),
    ],
  ),
];

/// Three colourful screens that show what the app can do and open any tool with a tap.
class TourPage extends StatefulWidget {
  const TourPage({super.key});

  @override
  State<TourPage> createState() => _TourPageState();
}

class _TourPageState extends State<TourPage> {
  final _controller = PageController();
  var _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  void _next() {
    if (_page == _slides.length - 1) {
      _close();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_page];
    final last = _page == _slides.length - 1;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FB),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: PageView.builder(
                  key: const ValueKey('tour-pages'),
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) => _SlideView(slide: _slides[i]),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
                  child: Row(
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsetsDirectional.only(end: 6),
                          width: i == _page ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(color: i == _page ? slide.to : AppColors.border, borderRadius: BorderRadius.circular(4)),
                        ),
                      const Spacer(),
                      FilledButton(
                        key: const ValueKey('tour-next'),
                        style: FilledButton.styleFrom(minimumSize: const Size(130, 50), backgroundColor: slide.to),
                        onPressed: _next,
                        child: Text(last ? 'Get started' : 'Next'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SafeArea(
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: TextButton(
                  key: const ValueKey('tour-skip'),
                  style: TextButton.styleFrom(foregroundColor: Colors.white, backgroundColor: Colors.white24),
                  onPressed: _close,
                  child: const Text('Skip'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final header = (box.maxHeight * 0.34).clamp(170.0, 300.0);
      final side = ((box.maxWidth - 560) / 2).clamp(AppSpacing.md, double.infinity);
      return SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              height: header,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [slide.from, slide.to]),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PositionedDirectional(top: -30, start: -30, child: _Bubble(size: 130, alpha: 0.12)),
                  PositionedDirectional(bottom: 18, end: 24, child: _Bubble(size: 70, alpha: 0.16)),
                  PositionedDirectional(top: header * 0.3, end: -20, child: _Bubble(size: 90, alpha: 0.1)),
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 2),
                    ),
                    child: Icon(slide.icon, size: 52, color: Colors.white),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(side, AppSpacing.lg, side, AppSpacing.md),
              child: Column(
                children: [
                  Text(
                    slide.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, height: 1.15, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    slide.body,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14.5, height: 1.4, color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Tap any tool to try it',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: slide.to),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (var r = 0; r < slide.tools.length; r += 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _ToolTile(tool: slide.tools[r])),
                            const SizedBox(width: AppSpacing.sm + 2),
                            Expanded(child: r + 1 < slide.tools.length ? _ToolTile(tool: slide.tools[r + 1]) : const SizedBox.shrink()),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size, required this.alpha});
  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: alpha),
      shape: BoxShape.circle,
    ),
  );
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.tool});
  final _Tool tool;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 1.5,
    shadowColor: tool.color.withValues(alpha: 0.35),
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      key: ValueKey('tour-tool-${tool.title}'),
      borderRadius: BorderRadius.circular(16),
      onTap: () => tool.open(context),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm + 4),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [tool.color.withValues(alpha: 0.75), tool.color]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(tool.icon, size: 22, color: Colors.white),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Text(
                tool.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w700, color: AppColors.ink),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
