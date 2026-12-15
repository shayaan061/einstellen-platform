import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'package:employee_attendance/models/attendance.dart';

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
