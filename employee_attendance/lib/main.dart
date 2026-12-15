import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:employee_attendance/app/attendance_app.dart';
import 'package:employee_attendance/app/attendance_controller.dart';
import 'package:employee_attendance/core/network/platform_api.dart';
import 'package:employee_attendance/core/services/session_store.dart';

export 'app/attendance_app.dart' show AttendanceApp;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final server = PlatformApi.configuredServer();
    runApp(
      AttendanceApp(
        controller: AttendanceController(
          PlatformApi(server, http.Client(), SecureSessionStore(server)),
        ),
      ),
    );
  } on FormatException catch (error) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(error.message),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
