import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ei_theme.dart';

abstract final class AttendanceTheme {
  static CupertinoThemeData cupertino(ThemeMode mode) => CupertinoThemeData(
    brightness: switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => null,
    },
    primaryColor: const CupertinoDynamicColor.withBrightness(
      color: Ei.navy,
      darkColor: Ei.lime,
    ),
    primaryContrastingColor: const CupertinoDynamicColor.withBrightness(
      color: CupertinoColors.white,
      darkColor: Ei.navy,
    ),
    scaffoldBackgroundColor: const CupertinoDynamicColor.withBrightness(
      color: Ei.iosCanvas,
      darkColor: Ei.darkCanvas,
    ),
    barBackgroundColor: const CupertinoDynamicColor.withBrightness(
      color: Color(0xe8ffffff),
      darkColor: Color(0xe1252e3a),
    ),
  );

  static final light = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: Ei.navy,
    ).copyWith(primary: Ei.navy, onPrimary: Colors.white),
    scaffoldBackgroundColor: Ei.canvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: Ei.navy,
      foregroundColor: Colors.white,
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    useMaterial3: true,
  );

  static final dark = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: Ei.navy,
      brightness: Brightness.dark,
    ).copyWith(primary: Ei.lime, onPrimary: Ei.navy),
    scaffoldBackgroundColor: Ei.darkCanvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: Ei.navy,
      foregroundColor: Colors.white,
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    useMaterial3: true,
  );
}
