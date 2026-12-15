part of '../attendance_screen.dart';

/// Floating preview cards on the sign-in screen: an illustration of what
/// Einstellen.AI does, not live data.
class _SignInPreview extends StatelessWidget {
  const _SignInPreview({required this.ios});

  final bool ios;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 206,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: 232,
            child: _card(dark: true, child: _pipeline()),
          ),
          Positioned(
            right: 0,
            top: ios ? 60 : 64,
            width: ios ? 200 : 204,
            child: _card(dark: false, child: _candidate()),
          ),
          Positioned(
            left: 14,
            top: 140,
            width: ios ? 190 : 196,
            child: _card(dark: true, child: _offer()),
          ),
        ],
      ),
    ),
  );

  /// On iOS the cards are glass (dark or light); on Android they are white.
  bool _light(bool dark) => !ios || !dark;

  Color _ink(bool dark) => _light(dark) ? Ei.ink : Colors.white;

  Color _soft(bool dark) => !ios
      ? Ei.muted
      : dark
      ? const Color(0xbfffffff)
      : const Color(0xff3c3c43);

  Widget _card({required bool dark, required Widget child}) {
    final radius = BorderRadius.circular(ios ? 22 : 20);
    final padded = DefaultTextStyle.merge(
      style: TextStyle(color: _ink(dark)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: child,
      ),
    );
    if (!ios) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x52000000),
              blurRadius: 34,
              offset: Offset(0, 14),
            ),
          ],
        ),
        child: padded,
      );
    }
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? const Color(0x21ffffff) : const Color(0x94ffffff),
            borderRadius: radius,
            border: Border.all(
              color: dark ? const Color(0x3dffffff) : const Color(0xccffffff),
            ),
          ),
          child: padded,
        ),
      ),
    );
  }

  Widget _pipeline() {
    const stages = [
      ('Applied', 1.0),
      ('Screening', .68),
      ('Interview', .42),
      ('Offer', .18),
    ];
    final track = ios ? const Color(0x2effffff) : const Color(0xffe5e8ef);
    final fill = ios ? Colors.white : Ei.navy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pipeline · Backend Engineer',
          style: TextStyle(fontSize: 11, color: _soft(true)),
        ),
        const SizedBox(height: 10),
        for (final (name, value) in stages)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  child: Text(name, style: const TextStyle(fontSize: 11)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 5,
                    alignment: AlignmentDirectional.centerStart,
                    decoration: BoxDecoration(
                      color: track,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: FractionallySizedBox(
                      widthFactor: value,
                      child: Container(
                        decoration: BoxDecoration(
                          color: fill,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _candidate() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ios ? const Color(0xffff375f) : Ei.pinkTint.$1,
            ),
            child: Text(
              'MI',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: ios ? Colors.white : Ei.pinkTint.$2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Meera Iyer',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(
                  'AI interview report ready',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: _soft(false)),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Text.rich(
            TextSpan(
              text: '8.6',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              children: [
                TextSpan(
                  text: ' /10',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: _soft(false),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Spacer(),
          Flexible(
            flex: 6,
            child: EiPill(
              'Recommended',
              height: 20,
              fontSize: 10,
              background: ios
                  ? const Color(0x3330d158)
                  : const Color(0xffe6f6ea),
              foreground: ios
                  ? const Color(0xff1f7a35)
                  : const Color(0xff166534),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _offer() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Offer · approval',
        style: TextStyle(fontSize: 10, color: _soft(true)),
      ),
      const Text(
        '₹24,00,000 · joins 1 Dec',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
