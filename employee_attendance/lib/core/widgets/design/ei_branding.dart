part of '../ei_design.dart';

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
