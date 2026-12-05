import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/text.dart';
import 'pdf_redact_cubit.dart' show parseColorCode;

const redactPalette = <int>[
  0x000000, 0x434343, 0x666666, 0x999999, 0xCCCCCC, 0xFFFFFF, //
  0xE53935, 0xF57C00, 0xFBC02D, 0x43A047, 0x1E88E5, 0x8E24AA,
  0xFFCDD2, 0xFFE0B2, 0xFFF9C4, 0xC8E6C9, 0xBBDEFB, 0xE1BEE7,
  0xB71C1C, 0xE65100, 0xF9A825, 0x1B5E20, 0x0D47A1, 0x4A148C,
];

String colorCode(int rgb) => '#${(rgb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Lets the user choose the colour boxes are painted in: a swatch, or a colour code typed or pasted. Returns 0xRRGGBB, or null when closed.
Future<int?> pickRedactColor(BuildContext context, int current) => showModalBottomSheet<int>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _ColorSheet(current: current),
);

class _ColorSheet extends StatefulWidget {
  const _ColorSheet({required this.current});
  final int current;

  @override
  State<_ColorSheet> createState() => _ColorSheetState();
}

class _ColorSheetState extends State<_ColorSheet> {
  late final TextEditingController _code = TextEditingController(text: colorCode(widget.current));
  late int _chosen = widget.current;
  bool _bad = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _typed(String text) {
    final parsed = parseColorCode(text);
    setState(() {
      _bad = parsed == null && text.trim().isNotEmpty;
      if (parsed != null) _chosen = parsed;
    });
  }

  void _set(int rgb) {
    _code.text = colorCode(rgb);
    setState(() {
      _chosen = rgb;
      _bad = false;
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    _code.text = text.trim();
    _typed(text);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Choose a colour', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in redactPalette)
                InkResponse(
                  key: ValueKey('redact-color-${c.toRadixString(16).padLeft(6, '0')}'),
                  onTap: () => _set(c),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Color(0xFF000000 | c),
                      shape: BoxShape.circle,
                      border: Border.all(color: c == _chosen ? AppColors.primary : AppColors.border, width: c == _chosen ? 3 : 1.5),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                key: const ValueKey('redact-color-preview'),
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Color(0xFF000000 | _chosen),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const ValueKey('redact-color-code'),
                  controller: _code,
                  autocorrect: false,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')), LengthLimitingTextInputFormatter(7)],
                  decoration: InputDecoration(
                    labelText: tr('Colour code'),
                    errorText: _bad ? tr('That is not a colour code.') : null,
                    suffixIcon: IconButton(
                      key: const ValueKey('redact-color-paste'),
                      tooltip: tr('Paste'),
                      icon: const Icon(AppIcons.paste),
                      onPressed: _paste,
                    ),
                  ),
                  onChanged: _typed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('redact-color-use'),
              onPressed: _bad ? null : () => Navigator.pop(context, _chosen),
              child: const Text('Use this colour'),
            ),
          ),
        ],
      ),
    ),
  );
}
