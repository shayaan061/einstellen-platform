import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:employee_attendance/app/attendance_controller.dart';
import 'package:employee_attendance/core/network/json.dart';
import 'package:employee_attendance/core/network/platform_api.dart';
import 'package:employee_attendance/models/attendance.dart';

import 'support/memory_session.dart';

void main() {
  const run = bool.fromEnvironment('TEST_LOCAL_PLATFORM');
  test(
    'logs in and records attendance against the local Platform demo',
    () async {
      final controller = AttendanceController(
        PlatformApi(
          Uri.parse('http://127.0.0.1:8000'),
          http.Client(),
          MemorySession(),
        ),
        locate: () async => const WorkLocation(28.6139, 77.209, 10),
      );
      addTearDown(controller.dispose);
      await controller.start();

      Future<void> login() async {
        await controller.sendCode('smoke@attendance.test');
        expect(controller.step, AppStep.code, reason: controller.message);
        await controller.verify('123456');
        expect(controller.step, AppStep.company, reason: controller.message);
        final company = controller.session!.companies.singleWhere(
          (company) => company.name == 'Northline Studio',
        );
        await controller.chooseCompany(company.id);
        expect(controller.step, AppStep.attendance, reason: controller.message);
        expect(controller.attendance, isNotNull, reason: controller.message);
        expect(controller.session?.account.email, 'smoke@attendance.test');
      }

      await login();
      final profile = await controller.api.employee('hrms/me/') as Json;
      final directory =
          await controller.api.employee('hrms/directory/') as List;
      expect(profile['employee_code'], isNotEmpty);
      expect(directory, isNotEmpty);
      if (controller.attendance!.checkedIn) await controller.punch();
      await controller.punch();
      expect(
        controller.attendance!.checkedIn,
        true,
        reason: controller.message,
      );
      expect(controller.attendance!.checkInTime, isNotNull);
      await controller.logout();
      expect(controller.step, AppStep.login);
      await login();
      expect(controller.attendance!.checkedIn, true);
      await controller.punch();
      expect(
        controller.attendance!.checkedIn,
        false,
        reason: controller.message,
      );
      final attendance = controller.attendance!;
      expect(attendance.checkOutTime, isNotNull);
      final date = DateTime.parse(attendance.recordedDate);
      final month = await controller.api.calendar(date);
      expect(month[date.day]?.firstIn, attendance.checkInTime);
      expect(month[date.day]?.lastOut, attendance.checkOutTime);
      await controller.logout();
    },
    skip: !run,
  );
}
