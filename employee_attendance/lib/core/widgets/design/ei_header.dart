part of '../ei_design.dart';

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
