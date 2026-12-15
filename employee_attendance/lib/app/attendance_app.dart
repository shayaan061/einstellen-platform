import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:employee_attendance/app/attendance_controller.dart';
import 'package:employee_attendance/features/views/auth/attendance_screen.dart';
import 'package:employee_attendance/theme/app_theme.dart';

class AttendanceApp extends StatefulWidget {
  const AttendanceApp({super.key, required this.controller, this.platform});

  final AttendanceController controller;
  final TargetPlatform? platform;

  @override
  State<AttendanceApp> createState() => _AttendanceAppState();
}

class _AttendanceAppState extends State<AttendanceApp> {
  static const _storage = FlutterSecureStorage();
  static const _themeKey = 'einstellen.ui.theme';
  late ThemeMode _themeMode;
  Future<void> _themeWrite = Future.value();
  bool _themeSelected = false;

  bool get _isIOS =>
      (widget.platform ?? defaultTargetPlatform) == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _themeMode = _isIOS ? ThemeMode.light : ThemeMode.system;
    unawaited(_restoreTheme());
  }

  Future<void> _restoreTheme() async {
    try {
      final stored = await _storage.read(key: _themeKey);
      if (!mounted || _themeSelected) return;
      for (final mode in ThemeMode.values) {
        if (mode.name == stored) {
          setState(() => _themeMode = mode);
          return;
        }
      }
    } on PlatformException {
      // Keep the default when the device's preference store is unavailable.
    } on MissingPluginException {
      // Keep the default in widget previews without native plugins.
    }
  }

  Future<bool> _setTheme(ThemeMode mode) async {
    _themeSelected = true;
    setState(() => _themeMode = mode);
    bool saved = false;
    _themeWrite = _themeWrite.then((_) async {
      try {
        await _storage.write(key: _themeKey, value: mode.name);
        saved = true;
      } on PlatformException {
        // The selected theme still applies to the running app.
      } on MissingPluginException {
        // The selected theme still applies in widget previews.
      }
    });
    await _themeWrite;
    return saved;
  }

  @override
  Widget build(BuildContext context) {
    final screen = AttendanceScreen(
      controller: widget.controller,
      ios: _isIOS,
      themeMode: _themeMode,
      onThemeChanged: _setTheme,
    );
    if (_isIOS) {
      return CupertinoApp(
        title: 'Einstellen Attendance',
        debugShowCheckedModeBanner: false,
        theme: AttendanceTheme.cupertino(_themeMode),
        home: screen,
      );
    }
    return MaterialApp(
      title: 'Einstellen Attendance',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: AttendanceTheme.light,
      darkTheme: AttendanceTheme.dark,
      home: screen,
    );
  }
}
