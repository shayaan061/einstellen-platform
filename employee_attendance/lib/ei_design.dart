import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Einstellen.AI design tokens shared by the Material and Cupertino screens.
abstract final class Ei {
  static const navy = Color(0xff0b1736);
  static const navyRaised = Color(0xff26355c);
  static const lime = Color(0xffc5f25c);
  static const limeDeep = Color(0xff9bcb2e);
  static const ink = Color(0xff0f172a);
  static const muted = Color(0xff5b6478);
  static const line = Color(0xffeef0f3);
  static const field = Color(0xfff8f9fb);
  static const fieldLine = Color(0xffcdd3dd);
  static const error = Color(0xffb42318);

  /// Text on the navy header.
  static const onNavy = Color(0xffffffff);
  static const onNavySoft = Color(0xffdde3ef);
  static const onNavyMuted = Color(0xffa9b4cc);

  /// Screen backgrounds.
  static const canvas = Color(0xfff2f3ee);
  static const iosCanvas = Color(0xfff2f2f7);
  static const darkCanvas = Color(0xff10151c);
  static const darkSurface = Color(0xff19212b);
  static const darkChip = Color(0xff232c38);

  /// Tinted shortcut backgrounds and their icon colors.
  static const limeTint = (Color(0xffeef9d2), Color(0xff3a4a12));
  static const blueTint = (Color(0xffe3edff), Color(0xff1d4ed8));
  static const purpleTint = (Color(0xfff1e9ff), Color(0xff6d28d9));
  static const amberTint = (Color(0xffffefd9), Color(0xff9a5b00));
  static const pinkTint = (Color(0xfffce7f3), Color(0xff9d174d));
  static const greenTint = (Color(0xffdcfce7), Color(0xff15803d));

  /// Attendance day tones (background, foreground).
  static const present = (Color(0xffdcfce7), Color(0xff15803d));
  static const halfDay = (Color(0xfffef3c7), Color(0xff92400e));
  static const absent = (Color(0xfffde8e8), Color(0xffb42318));
  static const missed = (Color(0xffffedd5), Color(0xffc2410c));
  static const leave = (Color(0xffe3edff), Color(0xff1d4ed8));
  static const holiday = (Color(0xffe8e7ff), Color(0xff4338ca));
  static const weeklyOff = (Color(0xffeef0f3), Color(0xff5b6478));
  static const onDuty = (Color(0xffccfbf1), Color(0xff0f766e));

  static const headerRadius = Radius.circular(32);
  static const cardShadow = [
    BoxShadow(color: Color(0x1a0b1736), blurRadius: 30, offset: Offset(0, 10)),
  ];
}

/// Colors that follow the light or dark appearance.
class EiPalette {
  const EiPalette._({
    required this.dark,
    required this.canvas,
    required this.surface,
    required this.text,
    required this.muted,
    required this.line,
    required this.chip,
    required this.primary,
    required this.onPrimary,
  });

  factory EiPalette.of(BuildContext context, {required bool ios}) {
    final dark = ios
        ? CupertinoTheme.brightnessOf(context) == Brightness.dark
        : Theme.of(context).brightness == Brightness.dark;
    return EiPalette._(
      dark: dark,
      canvas: dark
          ? Ei.darkCanvas
          : ios
          ? Ei.iosCanvas
          : Ei.canvas,
      surface: dark ? Ei.darkSurface : Colors.white,
      text: dark ? Colors.white : (ios ? const Color(0xff1c1c1e) : Ei.ink),
      muted: dark
          ? const Color(0xffa3adbf)
          : (ios ? const Color(0xff6c6c70) : Ei.muted),
      line: dark ? const Color(0xff2a3441) : Ei.line,
      chip: dark ? Ei.darkChip : Ei.canvas,
      primary: dark ? Ei.lime : Ei.navy,
      onPrimary: dark ? Ei.navy : Colors.white,
    );
  }

  final bool dark;
  final Color canvas;
  final Color surface;
  final Color text;
  final Color muted;
  final Color line;
  final Color chip;

  /// Filled buttons on cards: navy in light mode, lime in dark mode.
  final Color primary;
  final Color onPrimary;
}

/// A tappable area with platform press feedback.
class EiTap extends StatelessWidget {
  const EiTap({
    super.key,
    required this.ios,
    required this.onTap,
    required this.child,
    this.label,
    this.radius = 16,
  });

  final bool ios;
  final VoidCallback? onTap;
  final Widget child;
  final String? label;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) {
      return label == null ? child : Semantics(label: label, child: child);
    }
    return Semantics(
      label: label,
      button: true,
      child: ios
          ? CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: onTap,
              child: child,
            )
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: onTap,
                child: child,
              ),
            ),
    );
  }
}

/// The navy hero that tops every screen. On iOS it uses the glowing
/// “wall” gradient behind Liquid Glass controls.
class EiHeader extends StatelessWidget {
  const EiHeader({
    super.key,
    required this.ios,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 28),
    this.rounded = true,
    this.fill = false,
  });

  final bool ios;
  final Widget child;
  final EdgeInsets padding;
  final bool rounded;

  /// Grows to fill the available height (sign-in on iOS).
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final radius = rounded
        ? const BorderRadius.vertical(bottom: Ei.headerRadius)
        : BorderRadius.zero;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: DecoratedBox(
        decoration: BoxDecoration(color: Ei.navy, borderRadius: radius),
        child: Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: radius,
                child: ios
                    ? const EiWallGlow()
                    : const CustomPaint(painter: EiGridPainter()),
              ),
            ),
            Padding(
              padding: padding.copyWith(top: padding.top + top),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Ei.onNavy),
                child: IconTheme.merge(
                  data: const IconThemeData(color: Ei.onNavy),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The faint 24 px grid on Android's navy backgrounds.
class EiGridPainter extends CustomPainter {
  const EiGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x0affffff)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(EiGridPainter oldDelegate) => false;
}

/// Extra glows painted over the iOS wall gradient.
class EiWallGlow extends StatelessWidget {
  const EiWallGlow({super.key});

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-.76, -.64),
          radius: .8,
          colors: [Color(0x5cc5f25c), Color(0x00c5f25c)],
        ),
      ),
      child: _WallBlueGlow(),
    ),
  );
}

class _WallBlueGlow extends StatelessWidget {
  const _WallBlueGlow();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(.84, -.4),
        radius: .85,
        colors: [Color(0x994f8bff), Color(0x004f8bff)],
      ),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(.1, 1.1),
          radius: .95,
          colors: [Color(0x61a855f7), Color(0x00a855f7)],
        ),
      ),
      child: SizedBox.expand(),
    ),
  );
}

/// Frosted glass on the navy wall (iOS), or a soft translucent panel
/// (Android).
class EiGlass extends StatelessWidget {
  const EiGlass({
    super.key,
    required this.ios,
    required this.child,
    this.radius = 18,
    this.padding = const EdgeInsets.all(14),
  });

  final bool ios;
  final Widget child;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: ios ? const Color(0x21ffffff) : const Color(0x0fffffff),
        borderRadius: shape,
        border: Border.all(
          color: ios ? const Color(0x3dffffff) : const Color(0x14ffffff),
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (!ios) return panel;
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: panel,
      ),
    );
  }
}

/// A 44 pt round button on the navy header.
class EiHeaderButton extends StatelessWidget {
  const EiHeaderButton({
    super.key,
    required this.ios,
    required this.label,
    required this.onPressed,
    required this.child,
    this.background,
  });

  final bool ios;
  final String label;
  final VoidCallback? onPressed;
  final Widget child;
  final Color? background;

  @override
  Widget build(BuildContext context) => EiTap(
    ios: ios,
    label: label,
    radius: 22,
    onTap: onPressed,
    child: Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color:
            background ??
            (ios ? const Color(0x21ffffff) : const Color(0x14ffffff)),
        border: ios && background == null
            ? Border.all(color: const Color(0x3dffffff))
            : null,
      ),
      child: child,
    ),
  );
}

/// A round back button for the navy page header.
class EiBackButton extends StatelessWidget {
  const EiBackButton({super.key, required this.ios});

  final bool ios;

  @override
  Widget build(BuildContext context) {
    if (ios) {
      return EiHeaderButton(
        ios: true,
        label: 'Back',
        onPressed: () => Navigator.maybePop(context),
        child: const Icon(CupertinoIcons.back, size: 22, color: Ei.onNavy),
      );
    }
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0x14ffffff),
          foregroundColor: Ei.onNavy,
        ),
        onPressed: () => Navigator.maybePop(context),
        icon: const Icon(Icons.chevron_left_rounded, size: 24),
      ),
    );
  }
}

/// The header used by inner pages: back button, an eyebrow, a large title
/// and a short description.
class EiPageHeader extends StatelessWidget {
  const EiPageHeader({
    super.key,
    required this.ios,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.back = true,
    this.trailing,
    this.extra,
    this.overlap = 0,
  });

  final bool ios;
  final String title;
  final String? eyebrow;
  final String? subtitle;
  final bool back;
  final Widget? trailing;

  /// Content between the toolbar row and the title.
  final Widget? extra;

  /// Space left at the bottom for a card that overlaps the header.
  final double overlap;

  @override
  Widget build(BuildContext context) => EiHeader(
    ios: ios,
    padding: EdgeInsets.fromLTRB(20, 12, 20, 26 + overlap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (back || trailing != null)
          SizedBox(
            height: 44,
            child: Row(
              children: [
                if (back) EiBackButton(ios: ios),
                const Spacer(),
                ?trailing,
              ],
            ),
          ),
        if (extra case final extra?) ...[const SizedBox(height: 16), extra],
        SizedBox(height: back || trailing != null || extra != null ? 22 : 8),
        if (eyebrow case final eyebrow? when eyebrow.isNotEmpty)
          Text(
            eyebrow,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: .9,
              color: Ei.lime,
            ),
          ),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              fontSize: ios ? 30 : 28,
              height: 1.2,
              fontWeight: ios ? FontWeight.w700 : FontWeight.w600,
              letterSpacing: -.5,
            ),
          ),
        ),
        if (subtitle case final subtitle? when subtitle.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 13,
              height: 1.38,
              color: Ei.onNavyMuted,
            ),
          ),
        ],
      ],
    ),
  );
}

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

/// A destination in [EiBottomNav].
class EiNavItem {
  const EiNavItem({
    required this.label,
    required this.icon,
    this.activeIcon,
    this.center = false,
  });

  final String label;
  final IconData icon;
  final IconData? activeIcon;

  /// The raised lime check-in button in the middle of the bar.
  final bool center;
}

/// The floating navy tab bar with a raised lime check-in button.
class EiBottomNav extends StatelessWidget {
  const EiBottomNav({
    super.key,
    required this.ios,
    required this.items,
    required this.index,
    required this.onSelect,
  });

  final bool ios;
  final List<EiNavItem> items;
  final int index;
  final ValueChanged<int> onSelect;

  static const height = 68.0;

  @override
  Widget build(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    const radius = BorderRadius.all(Radius.circular(28));
    final bar = DecoratedBox(
      decoration: BoxDecoration(
        color: ios ? const Color(0xd60b1736) : Ei.navy,
        borderRadius: radius,
        border: ios ? Border.all(color: const Color(0x24ffffff)) : null,
      ),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: items[i].center
                      ? const SizedBox.shrink()
                      : _destination(items[i], i),
                ),
            ],
          ),
        ),
      ),
    );
    final centerIndex = items.indexWhere((item) => item.center);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SizedBox(
          height: height + 30,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    borderRadius: radius,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x4d0b1736),
                        blurRadius: 30,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: radius,
                    child: ios
                        ? BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                            child: bar,
                          )
                        : bar,
                  ),
                ),
              ),
              if (centerIndex >= 0)
                Positioned.fill(
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: i == centerIndex
                              ? Align(
                                  alignment: Alignment.topCenter,
                                  child: _centerButton(items[i], i, palette),
                                )
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _destination(EiNavItem item, int i) {
    final selected = i == index;
    final color = selected ? Ei.lime : Ei.onNavyMuted;
    return Semantics(
      selected: selected,
      child: EiTap(
        ios: ios,
        radius: 20,
        onTap: () => onSelect(i),
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? (item.activeIcon ?? item.icon) : item.icon,
                size: 22,
                color: color,
              ),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _centerButton(EiNavItem item, int i, EiPalette palette) => Semantics(
    selected: i == index,
    child: EiTap(
      ios: ios,
      label: item.label,
      radius: 30,
      onTap: () => onSelect(i),
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Ei.lime,
          border: Border.all(color: palette.canvas, width: 5),
          boxShadow: ios
              ? const [
                  BoxShadow(
                    color: Color(0x400b1736),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Icon(item.icon, size: 24, color: Ei.navy),
      ),
    ),
  );
}

/// The Einstellen.AI wordmark for dark backgrounds.
class EiWordmark extends StatelessWidget {
  const EiWordmark({super.key, this.size = 17});

  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Image.asset(
        'assets/brand/mark.png',
        height: size + 7,
        excludeFromSemantics: true,
      ),
      const SizedBox(width: 7),
      Text.rich(
        TextSpan(
          text: 'Einstellen',
          children: const [
            TextSpan(
              text: '.AI',
              style: TextStyle(color: Ei.onNavyMuted),
            ),
          ],
        ),
        semanticsLabel: 'Einstellen.AI',
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w600,
          letterSpacing: -.2,
          color: Ei.onNavy,
        ),
      ),
    ],
  );
}

/// Two-letter initials for an avatar.
String eiInitials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((part) => part.isNotEmpty)
    .take(2)
    .map((part) => part.characters.first)
    .join()
    .toUpperCase();
