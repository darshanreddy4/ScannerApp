import 'package:flutter/material.dart' hide Text;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/text.dart';
import 'docx_document.dart';

/// What the page setup sheet was closed with: a new [layout], or a request to open the header and footer dialog.
class PageSetupResult {
  const PageSetupResult({this.layout, this.headerFooter = false});
  final PageLayout? layout;
  final bool headerFooter;
}

const _papers = <(String, double, double)>[
  ('A3', 841.9, 1190.6),
  ('A4', 595.3, 841.9),
  ('A5', 419.5, 595.3),
  ('Letter', 612, 792),
  ('Legal', 612, 1008),
  ('Tabloid', 792, 1224),
];

const _margins = <(String, String, double, double)>[
  ('Normal', 'normal', 72, 72),
  ('Narrow', 'narrow', 36, 36),
  ('Moderate', 'moderate', 72, 54),
  ('Wide', 'wide', 72, 144),
];

const _borders = <(String, String, String, double)>[
  ('None', 'none', 'single', 0),
  ('Thin', 'thin', 'single', 0.75),
  ('Medium', 'medium', 'single', 1.5),
  ('Thick', 'thick', 'single', 3),
  ('Double', 'double', 'double', 1),
  ('Dashed', 'dashed', 'dashed', 1.25),
];

const _borderColors = <int>[0x000000, 0x1F3864, 0x2F5496, 0xC62828, 0x2E7D32, 0xEF6C00, 0x6A1B9A, 0x757575];

Future<PageSetupResult?> showPageSetup(BuildContext context, PageLayout current) => showModalBottomSheet<PageSetupResult>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _PageSetupSheet(current: current),
);

class _PageSetupSheet extends StatefulWidget {
  const _PageSetupSheet({required this.current});
  final PageLayout current;

  @override
  State<_PageSetupSheet> createState() => _PageSetupSheetState();
}

class _PageSetupSheetState extends State<_PageSetupSheet> {
  late PageLayout _l = widget.current;

  double get _short => _l.widthPt < _l.heightPt ? _l.widthPt : _l.heightPt;
  double get _long => _l.widthPt < _l.heightPt ? _l.heightPt : _l.widthPt;

  void _paper(double w, double h) => setState(() => _l = _l.landscape ? _l.copyWith(widthPt: h, heightPt: w) : _l.copyWith(widthPt: w, heightPt: h));

  void _landscape(bool on) {
    if (on == _l.landscape) return;
    setState(() => _l = _l.copyWith(widthPt: _l.heightPt, heightPt: _l.widthPt));
  }

  void _margin(double topBottom, double leftRight) => setState(() => _l = _l.copyWith(top: topBottom, bottom: topBottom, left: leftRight, right: leftRight));

  void _border(String style, double width) {
    if (width == 0) {
      setState(() => _l = _l.copyWith(border: null));
      return;
    }
    final old = _l.border;
    setState(
      () => _l = _l.copyWith(
        border: PageBorder(style: style, widthPt: width, color: old?.color ?? 0x000000),
      ),
    );
  }

  void _borderColor(int rgb) {
    final b = _l.border;
    if (b == null) return;
    setState(
      () => _l = _l.copyWith(
        border: PageBorder(style: b.style, widthPt: b.widthPt, color: rgb, spacePt: b.spacePt, fromText: b.fromText, sides: b.sides),
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.inkMuted, letterSpacing: 0.4),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final border = _l.border;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Page setup', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              _label('Paper size'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final p in _papers)
                    ChoiceChip(
                      key: ValueKey('page-size-${p.$1}'),
                      label: Text(p.$1),
                      selected: (_short - p.$2).abs() < 2 && (_long - p.$3).abs() < 2,
                      onSelected: (_) => _paper(p.$2, p.$3),
                    ),
                ],
              ),
              _label('Orientation'),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    key: const ValueKey('page-portrait'),
                    label: const Text('Portrait'),
                    selected: !_l.landscape,
                    onSelected: (_) => _landscape(false),
                  ),
                  ChoiceChip(
                    key: const ValueKey('page-landscape'),
                    label: const Text('Landscape'),
                    selected: _l.landscape,
                    onSelected: (_) => _landscape(true),
                  ),
                ],
              ),
              _label('Margins'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final m in _margins)
                    ChoiceChip(
                      key: ValueKey('page-margins-${m.$2}'),
                      label: Text(m.$1),
                      selected: (_l.top - m.$3).abs() < 1 && (_l.bottom - m.$3).abs() < 1 && (_l.left - m.$4).abs() < 1 && (_l.right - m.$4).abs() < 1,
                      onSelected: (_) => _margin(m.$3, m.$4),
                    ),
                ],
              ),
              _label('Page border'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final b in _borders)
                    ChoiceChip(
                      key: ValueKey('page-border-${b.$2}'),
                      label: Text(b.$1),
                      selected: b.$4 == 0 ? border == null : border != null && border.style == b.$3 && (border.widthPt - b.$4).abs() < 0.01,
                      onSelected: (_) => _border(b.$3, b.$4),
                    ),
                ],
              ),
              if (border != null) ...[
                _label('Border colour'),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    for (final c in _borderColors)
                      InkResponse(
                        key: ValueKey('page-border-color-${c.toRadixString(16).padLeft(6, '0')}'),
                        onTap: () => _borderColor(c),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Color(0xFF000000 | c),
                            shape: BoxShape.circle,
                            border: Border.all(color: border.color == c ? AppColors.primary : AppColors.border, width: border.color == c ? 3 : 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                key: const ValueKey('docx-header-footer'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.vertical_split_outlined),
                title: const Text('Header and footer'),
                trailing: const Icon(AppIcons.next),
                onTap: () => Navigator.pop(context, const PageSetupResult(headerFooter: true)),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('page-apply'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => Navigator.pop(context, PageSetupResult(layout: _l)),
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
