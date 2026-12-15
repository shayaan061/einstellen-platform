part of '../ei_design.dart';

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
