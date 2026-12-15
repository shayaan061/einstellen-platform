import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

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
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    final background = primary
        ? const Color(0xffc7f84c)
        : ios
        ? CupertinoColors.tertiarySystemFill.resolveFrom(context)
        : Theme.of(context).colorScheme.surfaceContainerHigh;
    final foreground = primary
        ? const Color(0xff0a152f)
        : destructive
        ? (ios
              ? CupertinoColors.systemRed.resolveFrom(context)
              : Theme.of(context).colorScheme.error)
        : (ios
              ? CupertinoColors.label.resolveFrom(context)
              : Theme.of(context).colorScheme.onSurface);
    final outline = ios
        ? CupertinoColors.separator.resolveFrom(context).withValues(alpha: .45)
        : Theme.of(context).colorScheme.outlineVariant;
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
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
    const padding = EdgeInsets.symmetric(horizontal: 14, vertical: 12);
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
          borderRadius: BorderRadius.circular(14),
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
        minimumSize: const Size(48, 46),
      ),
      onPressed: onPressed,
      child: content,
    );
  }
}
