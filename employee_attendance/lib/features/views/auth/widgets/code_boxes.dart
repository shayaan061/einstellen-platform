part of '../attendance_screen.dart';

/// Six code boxes over one invisible text field, so paste and one-time code
/// autofill keep working.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.ios,
    required this.autofill,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final bool ios;
  final bool autofill;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    return Semantics(
      label: 'Six-digit code',
      textField: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? focusNode.requestFocus : null,
        child: Stack(
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([controller, focusNode]),
              builder: (context, _) {
                final text = controller.text;
                return ExcludeSemantics(
                  child: Row(
                    children: [
                      for (var i = 0; i < 6; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _box(
                            palette,
                            i < text.length ? text[i] : '',
                            focusNode.hasFocus &&
                                (i == text.length ||
                                    (text.length == 6 && i == 5)),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: EditableText(
                  controller: controller,
                  focusNode: focusNode,
                  readOnly: !enabled,
                  autofocus: true,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  style: const TextStyle(fontSize: 1, color: Color(0x00000000)),
                  cursorColor: const Color(0x00000000),
                  backgroundCursorColor: const Color(0x00000000),
                  keyboardType: TextInputType.number,
                  autofillHints: autofill
                      ? const [AutofillHints.oneTimeCode]
                      : const [],
                  autocorrect: false,
                  enableSuggestions: false,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (controller.text.length == 6) onSubmitted();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _box(EiPalette palette, String digit, bool active) {
    if (ios) {
      final strong = digit.isNotEmpty || active;
      return Container(
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: strong ? palette.primary : const Color(0x263c3c43),
            width: strong ? 2 : 1,
          ),
          boxShadow: active
              ? const [BoxShadow(color: Color(0x99c5f25c), spreadRadius: 4)]
              : null,
        ),
        child: Text(
          digit,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
      );
    }
    return _materialBox(palette, digit, active);
  }

  Widget _materialBox(EiPalette palette, String digit, bool active) =>
      Container(
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          boxShadow: active
              ? const [BoxShadow(color: Color(0x8cc5f25c), spreadRadius: 4)]
              : null,
          color: digit.isNotEmpty || active
              ? palette.surface
              : (palette.dark ? Ei.darkChip : Ei.field),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: digit.isNotEmpty || active
                ? palette.primary
                : (palette.dark ? palette.line : Ei.fieldLine),
            width: digit.isNotEmpty || active ? 1.5 : 1,
          ),
        ),
        child: Text(
          digit,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
      );
}
