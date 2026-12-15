import 'package:employee_attendance/core/services/session_store.dart';

class MemorySession implements SessionStore {
  MemorySession({bool signedIn = false}) {
    if (signedIn) data = '{"sessionid":"test","csrftoken":"csrf"}';
  }

  String? data;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String? value) async => data = value;
}
