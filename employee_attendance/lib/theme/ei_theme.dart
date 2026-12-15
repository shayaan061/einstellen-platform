import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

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
