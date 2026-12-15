part of '../ei_design.dart';

/// A white rounded card.
class EiCard extends StatelessWidget {
  const EiCard({
    super.key,
    required this.ios,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.raised = false,
    this.radius,
  });

  final bool ios;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final bool raised;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    return Container(
      decoration: BoxDecoration(
        color: color ?? palette.surface,
        borderRadius: BorderRadius.circular(radius ?? (ios ? 26 : 24)),
        boxShadow: raised && !palette.dark ? Ei.cardShadow : null,
      ),
      padding: padding,
      child: child,
    );
  }
}

/// A section title with an optional trailing note or link.
class EiSectionTitle extends StatelessWidget {
  const EiSectionTitle(
    this.title, {
    super.key,
    required this.ios,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(2, 24, 2, 12),
  });

  final String title;
  final bool ios;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(
                  fontSize: ios ? 22 : 18,
                  fontWeight: ios ? FontWeight.w700 : FontWeight.w600,
                  letterSpacing: ios ? -.4 : -.2,
                  color: palette.text,
                ),
              ),
            ),
          ),
          if (trailing case final trailing?)
            DefaultTextStyle.merge(
              style: TextStyle(fontSize: ios ? 15 : 13, color: palette.muted),
              child: trailing,
            ),
        ],
      ),
    );
  }
}

/// A small rounded label.
class EiPill extends StatelessWidget {
  const EiPill(
    this.label, {
    super.key,
    required this.background,
    required this.foreground,
    this.icon,
    this.height = 28,
    this.fontSize = 12,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: height),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon case final icon?) ...[
          Icon(icon, size: fontSize + 3, color: foreground),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
      ],
    ),
  );
}

/// A filled pill button.
class EiButton extends StatelessWidget {
  const EiButton({
    super.key,
    required this.ios,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.background,
    this.foreground,
    this.iconColor,
    this.height = 52,
    this.fontSize,
    this.expand = true,
    this.radius,
  });

  final bool ios;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final Color? background;
  final Color? foreground;
  final Color? iconColor;
  final double height;
  final double? fontSize;

  /// Fills the available width; turn off inside a [Row].
  final bool expand;

  /// Corner radius; a pill when null.
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    final fill = background ?? palette.primary;
    final text = foreground ?? palette.onPrimary;
    final enabled = onPressed != null;
    return EiTap(
      ios: ios,
      onTap: onPressed,
      radius: radius ?? height / 2,
      child: Opacity(
        opacity: enabled ? 1 : .5,
        child: Container(
          width: expand ? double.infinity : null,
          constraints: BoxConstraints(minHeight: height),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(radius ?? height / 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon case final icon?) ...[
                Icon(icon, size: 18, color: iconColor ?? text),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: text,
                    fontSize: fontSize ?? (ios ? 17 : 16),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (trailingIcon case final icon?) ...[
                const SizedBox(width: 8),
                Icon(icon, size: 18, color: iconColor ?? text),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A round tinted shortcut with a label underneath.
class EiShortcut extends StatelessWidget {
  const EiShortcut({
    super.key,
    required this.ios,
    required this.label,
    required this.icon,
    required this.tint,
    required this.onTap,
  });

  final bool ios;
  final String label;
  final IconData icon;
  final (Color, Color) tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    final size = ios ? 52.0 : 50.0;
    return EiTap(
      ios: ios,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.dark ? tint.$2.withValues(alpha: .22) : tint.$1,
              ),
              child: Icon(
                icon,
                size: 22,
                color: palette.dark ? tint.$1 : tint.$2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: ios ? 13 : 12,
                fontWeight: FontWeight.w500,
                color: palette.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A rounded group of list rows separated by hairlines.
class EiGroup extends StatelessWidget {
  const EiGroup({super.key, required this.ios, required this.children});

  final bool ios;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    final radius = BorderRadius.circular(ios ? 26 : 22);
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0)
            Padding(
              padding: EdgeInsetsDirectional.only(start: ios ? 62 : 16),
              child: Container(
                height: ios ? .5 : 1,
                color: ios
                    ? CupertinoColors.separator.resolveFrom(context)
                    : palette.line,
              ),
            ),
          children[index],
        ],
      ],
    );
    return ClipRRect(
      borderRadius: radius,
      child: ios
          ? ColoredBox(color: palette.surface, child: column)
          : Material(color: palette.surface, child: column),
    );
  }
}
