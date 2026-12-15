import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:employee_attendance/theme/ei_theme.dart';

enum EmployeeActionStyle { primary, secondary, destructive }

class EmployeeActionButton extends StatelessWidget {
  const EmployeeActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.ios,
    this.style = EmployeeActionStyle.secondary,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool ios;
  final EmployeeActionStyle style;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final primary = style == EmployeeActionStyle.primary;
    final destructive = style == EmployeeActionStyle.destructive;
    final palette = EiPalette.of(context, ios: ios);
    const shape = StadiumBorder();
    final background = primary ? palette.primary : palette.surface;
    final foreground = primary
        ? palette.onPrimary
        : destructive
        ? (palette.dark ? const Color(0xffff8a80) : Ei.error)
        : palette.text;
    final outline = palette.dark ? palette.line : const Color(0xffdfe3ea);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon case final leading?) ...[
          Icon(leading, color: foreground, size: 18),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: onPressed == null
                  ? foreground.withValues(alpha: .55)
                  : foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    const padding = EdgeInsets.symmetric(horizontal: 18, vertical: 14);
    if (ios) {
      return DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: shape.copyWith(
            side: primary ? BorderSide.none : BorderSide(color: outline),
          ),
        ),
        child: CupertinoButton(
          color: background,
          disabledColor: CupertinoColors.quaternarySystemFill.resolveFrom(
            context,
          ),
          borderRadius: BorderRadius.circular(999),
          padding: padding,
          onPressed: onPressed,
          child: content,
        ),
      );
    }
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        shape: shape,
        side: primary ? BorderSide.none : BorderSide(color: outline),
        padding: padding,
        minimumSize: const Size(48, 48),
      ),
      onPressed: onPressed,
      child: content,
    );
  }
}
