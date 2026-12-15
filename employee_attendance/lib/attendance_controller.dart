import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'platform_api.dart';

enum AppStep { loading, login, code, authenticator, company, attendance }

class LocationUnavailable implements Exception {
  const LocationUnavailable(this.message, {this.settings = false});

  final String message;
  final bool settings;
}

Future<WorkLocation> getCheckInLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const LocationUnavailable(
      'Turn on Location Services and try again.',
      settings: true,
    );
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.deniedForever) {
    throw const LocationUnavailable(
      'Allow location for Einstellen Attendance in Settings, then try again.',
      settings: true,
    );
  }
  if (permission != LocationPermission.whileInUse &&
      permission != LocationPermission.always) {
    throw const LocationUnavailable(
      'Location is required to check in. Allow access and try again.',
    );
  }
  try {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
    return WorkLocation(
      position.latitude,
      position.longitude,
      position.accuracy,
    );
  } on TimeoutException {
    throw const LocationUnavailable(
      'Location is taking too long. Move to an open area and try again.',
    );
  } on LocationServiceDisabledException {
    throw const LocationUnavailable(
      'Turn on Location Services and try again.',
      settings: true,
    );
  }
}

class AttendanceController extends ChangeNotifier {
  AttendanceController(this.api, {this.locate = getCheckInLocation});

  final PlatformApi api;
  final Future<WorkLocation> Function() locate;
  AppStep step = AppStep.loading;
  bool busy = false;
  bool needsRefresh = false;
  bool showLocationSettings = false;
  String? message;
  String email = '';
  PlatformSession? session;
  Attendance? attendance;
  bool _disposed = false;

  Future<void> start() => _run(() async {
    if (await api.restore()) {
      await _restoreSession();
    } else {
      step = AppStep.login;
    }
  });

  Future<void> sendCode(String value) => _run(() async {
    final destination = value.trim().toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(destination)) {
      throw const PlatformFailure('Enter your registered work email.');
    }
    await api.requestCode(destination);
    email = destination;
    step = AppStep.code;
  });

  Future<void> resendCode() async {
    await sendCode(email);
  }

  Future<void> changeEmail() => _run(() async {
    await api.clear();
    step = AppStep.login;
  });

  Future<void> verify(String value) => _run(() async {
    final code = value.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      throw const PlatformFailure('Enter the six-digit code.');
    }
    final data = step == AppStep.authenticator
        ? await api.verifyMfa(code)
        : await api.verifyCode(email, code);
    if (data['mfa_required'] == true) {
      if (data['enrol'] == true) {
        throw const PlatformFailure(
          'Set up your authenticator in the Platform web app, then log in here.',
        );
      }
      step = AppStep.authenticator;
      return;
    }
    await _applySession(PlatformSession(data));
  });

  Future<void> _restoreSession() async {
    final data = await api.session();
    if (data == null) {
      await _clearUiSession();
      return;
    }
    await _applySession(data);
  }

  Future<void> _applySession(PlatformSession data) async {
    session = data;
    attendance = null;
    if (data.companies.isEmpty) {
      try {
        await api.logout();
      } on PlatformFailure {
        // Local credentials have already been cleared.
      }
      step = AppStep.login;
      session = null;
      throw const PlatformFailure(
        'Your Platform account has no company membership.',
      );
    }
    step = AppStep.company;
    if (data.active == null && data.companies.length == 1) {
      session = await api.selectCompany(data.companies.single.id);
    }
    if (session?.active != null) {
      step = AppStep.attendance;
      if (session!.canAttend) await _loadAttendance();
    }
  }

  Future<void> chooseCompany(String id) => _run(() async {
    try {
      await _applySession(await api.selectCompany(id));
    } on PlatformFailure catch (failure) {
      if (step == AppStep.company && failure.status == null) {
        await _restoreSession();
      }
      rethrow;
    }
  });

  void showCompanies() {
    if (busy) return;
    step = AppStep.company;
    message = null;
    _update();
  }

  void returnToAttendance() {
    if (busy || session?.active == null) return;
    step = AppStep.attendance;
    _update();
  }

  Future<void> _loadAttendance({String? previousShiftDate}) async {
    needsRefresh = true;
    attendance = await api.attendance(previousShiftDate: previousShiftDate);
    needsRefresh = false;
  }

  Future<void> refresh() {
    if (step == AppStep.loading) return start();
    if (step != AppStep.attendance) return Future.value();
    return _run(() async {
      if (session?.canAttend == true) {
        await _loadAttendance(previousShiftDate: attendance?.recordedDate);
      } else {
        await _restoreSession();
      }
    });
  }

  Future<void> sessionExpired() => _run(_restoreSession);

  Future<void> punch() => _run(() async {
    final before = attendance;
    if (step != AppStep.attendance ||
        needsRefresh ||
        before == null ||
        !before.canPunch) {
      return;
    }
    final checkIn = !before.checkedIn;
    final location = checkIn ? await locate() : null;
    try {
      attendance = await api.punch(checkIn, location);
      // After an overnight checkout, the server may switch its status view to
      // today's date. Read the prior day's recorded checkout from the same API.
      if (!checkIn && attendance?.checkOutTime == null) {
        await _loadAttendance(previousShiftDate: before.recordedDate);
      }
    } on PlatformFailure {
      try {
        await _loadAttendance(previousShiftDate: before.recordedDate);
      } on PlatformFailure catch (refreshFailure) {
        if (refreshFailure.status == 401) rethrow;
        throw const PlatformFailure(
          'Status could not be confirmed. Refresh before trying again.',
        );
      }
      final current = attendance!;
      if (current.samePunches(before) || current.checkedIn != checkIn) {
        rethrow;
      }
    }
  });

  Future<void> logout() => _run(() async {
    try {
      await api.logout();
    } on PlatformFailure {
      message = 'Logged out on this device. Platform could not be reached.';
    } finally {
      _reset();
      email = '';
    }
  });

  Future<void> _clearUiSession() async {
    await api.clear();
    _reset();
  }

  void _reset() {
    step = AppStep.login;
    session = null;
    attendance = null;
    needsRefresh = false;
  }

  Future<void> _run(Future<void> Function() work) async {
    if (busy || _disposed) return;
    busy = true;
    message = null;
    showLocationSettings = false;
    _update();
    try {
      await work();
    } on LocationUnavailable catch (error) {
      message = error.message;
      showLocationSettings = error.settings;
    } on PlatformFailure catch (error) {
      if (error.isSessionExpired) {
        await _clearUiSession();
      }
      message = error.message;
    } on Exception {
      message = 'Could not complete the request. Try again.';
    } on TypeError {
      message = 'Platform returned an unexpected response. Check the API URL.';
    } finally {
      busy = false;
      _update();
    }
  }

  void _update() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    api.close();
    super.dispose();
  }
}
