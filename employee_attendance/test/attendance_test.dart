import 'dart:async';
import 'dart:convert';

import 'package:employee_attendance/attendance_controller.dart';
import 'package:employee_attendance/ei_design.dart';
import 'package:employee_attendance/employee_action_button.dart';
import 'package:employee_attendance/main.dart';
import 'package:employee_attendance/platform_api.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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

const session = {
  'account': {
    'first_name': 'Asha',
    'last_name': 'Rao',
    'email': 'asha@acme.test',
  },
  'tenants': [
    {'id': 'acme', 'name': 'Acme Studio'},
  ],
  'active': {'tenant_id': 'acme'},
};

Json status({bool checkedIn = false, bool overnight = false}) => {
  'checked_in': checkedIn,
  'web_checkin': true,
  'timezone': 'Asia/Kolkata',
  'date': overnight ? '2026-12-13' : '2026-12-14',
  'punches': checkedIn
      ? [
          {'at': overnight ? '23:10' : '09:15', 'direction': 'in'},
        ]
      : [],
};

http.Response jsonResponse(Object data, [int status = 200, String? cookies]) =>
    http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json', 'set-cookie': ?cookies},
    );

PlatformApi api(MockClient client, MemorySession storage) =>
    PlatformApi(Uri.parse('https://platform.test'), client, storage);

void expectLightCupertinoScreen(WidgetTester tester, TargetPlatform platform) {
  if (platform != TargetPlatform.iOS) return;
  final screen = find.byType(CupertinoPageScaffold).last;
  final theme = CupertinoTheme.of(tester.element(screen));
  expect(theme.brightness, Brightness.light);
  expect(
    (tester.widget<CupertinoPageScaffold>(screen).backgroundColor ??
            theme.scaffoldBackgroundColor)
        .toARGB32(),
    0xfff2f2f7,
  );
}

Future<void> openAttendanceTab(
  WidgetTester tester,
  TargetPlatform platform,
) async {
  await tester.tap(
    find.descendant(
      of: find.byType(EiBottomNav),
      matching: find.byIcon(
        platform == TargetPlatform.iOS
            ? CupertinoIcons.arrow_right_to_line
            : Icons.login_rounded,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test('logs in with Platform cookies and uses rotated CSRF on logout', () async {
    final store = MemorySession();
    final platform = api(
      MockClient((request) async {
        switch (request.url.path) {
          case '/v1/auth/csrf/':
            return http.Response(
              '',
              204,
              headers: {'set-cookie': 'csrftoken=before; Path=/'},
            );
          case '/v1/auth/code/':
            expect(request.headers['x-csrftoken'], 'before');
            expect(jsonDecode(request.body), {'email': 'employee@acme.test'});
            return http.Response('', 202);
          case '/v1/auth/verify/':
            return jsonResponse(
              session,
              200,
              'csrftoken=after; Path=/, sessionid=logged-in; Expires=Thu, 01 Jan 2099 00:00:00 GMT; Path=/',
            );
          case '/v1/hrms/me/attendance/':
            expect(request.headers['cookie'], contains('sessionid=logged-in'));
            return jsonResponse({'now': status()});
          case '/v1/auth/logout/':
            expect(request.headers['x-csrftoken'], 'after');
            expect(request.headers['origin'], 'https://platform.test');
            return http.Response(
              '',
              204,
              headers: {'set-cookie': 'sessionid=; Max-Age=0; Path=/'},
            );
        }
        fail('Unexpected request ${request.url}');
      }),
      store,
    );
    final controller = AttendanceController(platform);
    await controller.start();
    await controller.sendCode('Employee@Acme.Test');
    await controller.verify('246810');
    expect(controller.step, AppStep.attendance);
    expect(store.data, contains('logged-in'));
    await controller.logout();
    expect(controller.step, AppStep.login);
    expect(store.data, isNull);
    controller.dispose();
  });

  test('denied location sends no punch', () async {
    final platform = api(
      MockClient((request) async {
        if (request.url.path.endsWith('/punch/')) {
          fail('Punch requires location.');
        }
        return jsonResponse(
          request.url.path == '/v1/session/' ? session : {'now': status()},
        );
      }),
      MemorySession(signedIn: true),
    );
    final controller = AttendanceController(
      platform,
      locate: () async {
        throw const LocationUnavailable('Location denied.');
      },
    );
    await controller.start();
    await controller.punch();
    expect(controller.message, 'Location denied.');
    expect(controller.attendance?.checkedIn, false);
    controller.dispose();
  });

  test(
    'reconciles a lost check-in response and ignores the second tap',
    () async {
      final reached = Completer<void>();
      final reply = Completer<http.Response>();
      var punches = 0;
      var statusReads = 0;
      final platform = api(
        MockClient((request) async {
          switch (request.url.path) {
            case '/v1/session/':
              return jsonResponse(session);
            case '/v1/hrms/me/attendance/':
              statusReads++;
              return jsonResponse({'now': status(checkedIn: punches > 0)});
            case '/v1/hrms/me/attendance/punch/':
              punches++;
              expect(jsonDecode(request.body), {
                'direction': 'in',
                'mobile': true,
                'lat': 28.6,
                'lng': 77.2,
                'accuracy': 10.0,
              });
              reached.complete();
              return reply.future;
          }
          fail('Unexpected request ${request.url}');
        }),
        MemorySession(signedIn: true),
      );
      final controller = AttendanceController(
        platform,
        locate: () async => const WorkLocation(28.6, 77.2, 10),
      );
      await controller.start();
      final pending = controller.punch();
      await reached.future;
      await controller.punch();
      reply.completeError(http.ClientException('connection lost after commit'));
      await pending;
      expect(punches, 1);
      expect(statusReads, 2);
      expect(controller.attendance?.checkedIn, true);
      expect(controller.message, isNull);
      controller.dispose();
    },
  );

  test('blocks another punch until status can be refreshed', () async {
    var offline = false;
    var punches = 0;
    final platform = api(
      MockClient((request) async {
        if (request.url.path.endsWith('/punch/')) {
          punches++;
          offline = true;
        }
        if (offline) throw http.ClientException('offline');
        return jsonResponse(
          request.url.path == '/v1/session/' ? session : {'now': status()},
        );
      }),
      MemorySession(signedIn: true),
    );
    final controller = AttendanceController(
      platform,
      locate: () async => const WorkLocation(1, 2, 10),
    );
    await controller.start();
    await controller.punch();
    expect(controller.needsRefresh, true);
    await controller.punch();
    expect(punches, 1);
    offline = false;
    await controller.refresh();
    expect(controller.needsRefresh, false);
    controller.dispose();
  });

  test(
    'shows overnight checkout from history without requesting location',
    () async {
      var checkedIn = true;
      final platform = api(
        MockClient((request) async {
          switch (request.url.path) {
            case '/v1/session/':
              return jsonResponse(session);
            case '/v1/hrms/me/attendance/':
              return jsonResponse({
                'now': status(checkedIn: checkedIn, overnight: checkedIn),
                'days': [
                  if (!checkedIn)
                    {
                      'date': '2026-12-13',
                      'first_in': '23:10',
                      'last_out': '06:00',
                    },
                ],
              });
            case '/v1/hrms/me/attendance/punch/':
              expect(jsonDecode(request.body), {
                'direction': 'out',
                'mobile': true,
              });
              checkedIn = false;
              return jsonResponse(status(), 201);
          }
          fail('Unexpected request ${request.url}');
        }),
        MemorySession(signedIn: true),
      );
      final controller = AttendanceController(
        platform,
        locate: () async => throw StateError('Cannot prompt on checkout.'),
      );
      await controller.start();
      await controller.punch();
      expect(controller.attendance?.checkedIn, false);
      expect(controller.attendance?.checkOutTime, '06:00');
      expect(controller.attendance?.recordedDate, '2026-12-13');
      controller.dispose();
    },
  );

  test(
    'matches Platform web by showing the first check-in and latest checkout',
    () {
      final punches = [
        {'direction': 'in', 'at': '09:00'},
        {'direction': 'out', 'at': '12:00'},
        {'direction': 'in', 'at': '13:00'},
      ];
      final open = Attendance({...status(checkedIn: true), 'punches': punches});
      expect(open.checkInTime, '09:00');
      expect(open.checkOutTime, isNull);
      final closed = Attendance({
        ...status(),
        'punches': [
          ...punches,
          {'direction': 'out', 'at': '17:30'},
        ],
      });
      expect(closed.checkInTime, '09:00');
      expect(closed.checkOutTime, '17:30');
    },
  );

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'remembers the theme and follows system appearance on ${platform.name}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        AttendanceApp app() => AttendanceApp(
          controller: AttendanceController(
            api(
              MockClient((request) async {
                if (request.url.path == '/v1/session/') {
                  return jsonResponse(session);
                }
                if (request.url.path == '/v1/hrms/me/attendance/') {
                  return jsonResponse({'now': status()});
                }
                fail('Unexpected request ${request.url}');
              }),
              MemorySession(signedIn: true),
            ),
          ),
          platform: platform,
        );

        Brightness brightness() {
          if (platform == TargetPlatform.iOS) {
            return CupertinoTheme.brightnessOf(
              tester.element(find.byType(CupertinoPageScaffold).last),
            );
          }
          return Theme.of(
            tester.element(find.byType(Scaffold).last),
          ).brightness;
        }

        Future<void> choose(String mode) async {
          await tester.tap(find.text('Me'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Theme'));
          await tester.pumpAndSettle();
          await tester.tap(find.text(mode));
          await tester.pumpAndSettle();
        }

        await tester.pumpWidget(app());
        await tester.pumpAndSettle();
        await choose('Dark');
        expect(brightness(), Brightness.dark);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(app());
        await tester.pumpAndSettle();
        expect(brightness(), Brightness.dark);
        await choose('System');
        expect(brightness(), Brightness.light);
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        expect(brightness(), Brightness.dark);
      },
    );

    testWidgets(
      'shows leave details and grouped account tools on ${platform.name}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(350, 850);
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final controller = AttendanceController(
          api(
            MockClient((request) async {
              switch (request.url.path) {
                case '/v1/session/':
                  return jsonResponse({
                    ...session,
                    'active': {
                      'tenant_id': 'acme',
                      'modules': ['hrms'],
                      'permissions': ['hrms.self_service'],
                      'features_off': ['hrms.attendance'],
                    },
                  });
                case '/v1/hrms/me/home/':
                  return jsonResponse({});
                case '/v1/hrms/me/':
                  return jsonResponse({
                    'name': 'Asha Rao',
                    'employee_code': 'EMP-24',
                  });
                case '/v1/hrms/me/leave/':
                  return jsonResponse({
                    'today': '2026-12-15',
                    'year': 2026,
                    'backdate_days': 7,
                    'types': [
                      {
                        'id': 'a7119cab-687b-48d3-ae31-c521dc5d048e',
                        'name': 'Annual leave',
                      },
                    ],
                    'balances': [
                      {'name': 'Annual leave', 'available': '8.50'},
                    ],
                    'requests': [
                      {
                        'id': '9846705a-af8e-42b0-b9bd-2ee7cb87cc18',
                        'leave_type': {'name': 'Personal leave'},
                        'start_date': '2026-12-21',
                        'end_date': '2026-12-21',
                        'status': 'approved',
                        'decision_note': 'Approved by your manager',
                      },
                    ],
                    'holidays': [
                      {'date': '2026-12-25', 'name': 'Christmas Day'},
                    ],
                  });
              }
              fail('Unexpected request ${request.url}');
            }),
            MemorySession(signedIn: true),
          ),
        );
        await tester.pumpWidget(
          AttendanceApp(controller: controller, platform: platform),
        );
        await tester.pumpAndSettle();
        final navigation = find.byType(EiBottomNav);
        if (platform == TargetPlatform.iOS) {
          expect(
            find.descendant(
              of: navigation,
              matching: find.byType(BackdropFilter),
            ),
            findsOneWidget,
          );
        }
        Finder tab(String label) =>
            find.descendant(of: navigation, matching: find.text(label));
        await tester.tap(tab('Time off'));
        await tester.pumpAndSettle();
        expectLightCupertinoScreen(tester, platform);
        expect(find.text('8.5 days'), findsOneWidget);
        await tester.tap(find.text('Personal leave'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Approved by your manager'), findsOneWidget);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Holidays'));
        await tester.pumpAndSettle();
        expect(find.text('Christmas Day'), findsOneWidget);
        expect(find.text('Personal leave'), findsNothing);
        final apply = find.widgetWithText(
          EmployeeActionButton,
          'Apply for leave',
        );
        expect(
          tester.widget<EmployeeActionButton>(apply).style,
          EmployeeActionStyle.primary,
        );
        await tester.tap(apply);
        await tester.pumpAndSettle();
        expectLightCupertinoScreen(tester, platform);
        expect(
          find.byType(
            platform == TargetPlatform.iOS ? CupertinoTextField : TextField,
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Dec 15, 2026').first);
        await tester.pumpAndSettle();
        expect(
          find.byType(
            platform == TargetPlatform.iOS
                ? CupertinoDatePicker
                : DatePickerDialog,
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(tab('Me'));
        await tester.pumpAndSettle();
        expectLightCupertinoScreen(tester, platform);
        expect(find.text('View profile'), findsOneWidget);
        expect(find.text('Work'), findsOneWidget);
        expect(find.text('Pay'), findsNothing);
        final logout = find.widgetWithText(EmployeeActionButton, 'Log out');
        expect(
          tester.widget<EmployeeActionButton>(logout).style,
          EmployeeActionStyle.destructive,
        );
        await tester.tap(find.text('View profile'));
        await tester.pumpAndSettle();
        expect(find.text('EMP-24'), findsOneWidget);
        expectLightCupertinoScreen(tester, platform);
      },
    );

    testWidgets(
      'fits the Home shortcuts on a narrow screen on ${platform.name}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 660);
        tester.platformDispatcher.textScaleFactorTestValue = 1.4;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final controller = AttendanceController(
          api(
            MockClient((request) async {
              switch (request.url.path) {
                case '/v1/session/':
                  return jsonResponse({
                    ...session,
                    'active': {
                      'tenant_id': 'acme',
                      'modules': ['hrms', 'payroll'],
                      'permissions': [
                        'hrms.self_service',
                        'payroll.self_service',
                      ],
                    },
                  });
                case '/v1/hrms/me/attendance/':
                  return jsonResponse({'now': status()});
                case '/v1/hrms/me/home/':
                  return jsonResponse({});
              }
              fail('Unexpected request ${request.url}');
            }),
            MemorySession(signedIn: true),
          ),
        );
        await tester.pumpWidget(
          AttendanceApp(controller: controller, platform: platform),
        );
        await tester.pumpAndSettle();
        Size tileSize(String label) => tester.getSize(
          find
              .ancestor(of: find.text(label), matching: find.byType(EiShortcut))
              .first,
        );
        expect(tileSize('Payslips'), tileSize('Org chart'));
        expect(tileSize('Directory'), tileSize('Documents'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'shows Platform worked time and shift length on ${platform.name}',
      (tester) async {
        final controller = AttendanceController(
          api(
            MockClient((request) async {
              if (request.url.path == '/v1/session/') {
                return jsonResponse(session);
              }
              if (request.url.path == '/v1/hrms/me/attendance/') {
                return jsonResponse({
                  'now': {
                    ...status(checkedIn: true),
                    'worked_so_far': 302,
                    'shift': {
                      'hours': 8,
                      'name': 'Day shift',
                      'break_minutes': 30,
                    },
                  },
                });
              }
              fail('Unexpected request ${request.url}');
            }),
            MemorySession(signedIn: true),
          ),
        );
        await tester.pumpWidget(
          AttendanceApp(controller: controller, platform: platform),
        );
        await tester.pumpAndSettle();
        await openAttendanceTab(tester, platform);
        expect(find.text('Time at work'), findsOneWidget);
        expect(find.text('05:02:00'), findsOneWidget);
        expect(find.text('of 8h scheduled'), findsOneWidget);
        expect(find.textContaining('Break'), findsNothing);
      },
    );

    testWidgets(
      'fixes a missed checkout from the calendar on ${platform.name}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(500, 950);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        Json? saved;
        final controller = AttendanceController(
          api(
            MockClient((request) async {
              switch (request.url.path) {
                case '/v1/session/':
                  return jsonResponse(session);
                case '/v1/hrms/me/attendance/':
                  return jsonResponse({
                    'now': status(),
                    'days': [
                      {
                        'date': '2026-12-13',
                        'status': 'missed_punch',
                        'first_in': '09:00',
                      },
                    ],
                    'correction_window_days': 7,
                    'corrections': [?saved],
                  });
                case '/v1/hrms/me/attendance/corrections/':
                  expect(saved, isNull);
                  expect(request.headers['x-csrftoken'], 'csrf');
                  final body = jsonDecode(request.body) as Json;
                  expect(body, {
                    'date': '2026-12-13',
                    'in_time': '09:00',
                    'out_time': '18:15',
                    'reason': 'Forgot to check out',
                  });
                  saved = {...body, 'status': 'pending'};
                  if (platform == TargetPlatform.android) {
                    throw http.ClientException('The response was lost.');
                  }
                  return jsonResponse(saved!, 201);
              }
              fail('Unexpected request ${request.url}');
            }),
            MemorySession(signedIn: true),
          ),
        );
        await tester.pumpWidget(
          AttendanceApp(controller: controller, platform: platform),
        );
        await tester.pumpAndSettle();
        await openAttendanceTab(tester, platform);
        await tester.tap(find.text('Attendance calendar'));
        await tester.pumpAndSettle();
        expectLightCupertinoScreen(tester, platform);
        await tester.tap(find.text('13'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Request a correction'));
        await tester.pumpAndSettle();
        expectLightCupertinoScreen(tester, platform);
        expect(
          find.textContaining(RegExp(r'Recorded: 9:00\s*AM')),
          findsOneWidget,
        );
        await tester.tap(find.text('Set time'));
        await tester.pumpAndSettle();
        if (platform == TargetPlatform.iOS) {
          tester
              .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
              .onDateTimeChanged(DateTime(2000, 1, 1, 18, 15));
          await tester.tap(find.text('Done'));
        } else {
          await tester.tap(find.byTooltip('Switch to text input mode'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).at(0), '6');
          await tester.enterText(find.byType(TextField).at(1), '15');
          await tester.tap(find.text('PM'));
          await tester.tap(find.text('OK'));
        }
        await tester.pumpAndSettle();
        expect(find.textContaining(RegExp(r'^6:15\s*PM$')), findsOneWidget);
        await tester.tap(find.text('Forgot to check out'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Send for approval'));
        await tester.pumpAndSettle();
        expect(find.text('Correction sent for approval.'), findsOneWidget);
        expect(find.text('Request a correction'), findsNothing);
      },
    );

    testWidgets('loads company-scoped expenses on ${platform.name}', (
      tester,
    ) async {
      final controller = AttendanceController(
        api(
          MockClient((request) async {
            expect(request.headers['cookie'], contains('sessionid=test'));
            switch (request.url.path) {
              case '/v1/session/':
                return jsonResponse({
                  ...session,
                  'active': {
                    'tenant_id': 'acme',
                    'modules': ['hrms', 'finance'],
                    'permissions': [
                      'hrms.self_service',
                      'finance.self_service',
                    ],
                    'features_off': ['hrms.attendance', 'hrms.leave'],
                  },
                });
              case '/v1/hrms/me/home/':
                return jsonResponse({});
              case '/v1/finance/me/expenses/':
                return jsonResponse([
                  {
                    'title': 'Airport transfer',
                    'status': 'draft',
                    'total_minor': 28000,
                  },
                ]);
            }
            fail('Unexpected request ${request.url}');
          }),
          MemorySession(signedIn: true),
        ),
      );
      await tester.pumpWidget(
        AttendanceApp(controller: controller, platform: platform),
      );
      await tester.pumpAndSettle();
      expect(find.text('Attendance calendar'), findsNothing);
      expect(find.text('Time off'), findsNothing);
      expect(find.text('Payslips'), findsNothing);
      await tester.tap(find.text('Me'));
      await tester.pumpAndSettle();
      final expenses = find.text('My expenses');
      await tester.dragUntilVisible(
        expenses.hitTestable(),
        find.byType(Scrollable).first,
        const Offset(0, -250),
      );
      await tester.tap(expenses.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Airport transfer'), findsOneWidget);
      expect(find.text('Acme Studio'), findsOneWidget);
    });

    testWidgets(
      'shows the signed-in account and calendar on ${platform.name}',
      (tester) async {
        final calendarMonths = <String?>[];
        final storage = MemorySession(signedIn: true);
        final client = MockClient((request) async {
          expect(request.headers['cookie'], contains('sessionid=test'));
          switch (request.url.path) {
            case '/v1/session/':
              return jsonResponse(session);
            case '/v1/hrms/me/attendance/':
              final month = request.url.queryParameters['month'];
              if (month != null) calendarMonths.add(month);
              return jsonResponse({
                'now': status(checkedIn: true),
                'days': [
                  if (month == '12')
                    {
                      'date': '2026-12-14',
                      'status': 'present',
                      'first_in': '09:00',
                      'last_out': '17:30',
                      'worked_minutes': 510,
                    },
                  if (month == '11')
                    {
                      'date': '2026-11-06',
                      'status': 'holiday',
                      'holiday': 'Founders Day',
                    },
                ],
              });
          }
          fail('Unexpected request ${request.url}');
        });
        final controller = AttendanceController(api(client, storage));
        await tester.pumpWidget(
          AttendanceApp(controller: controller, platform: platform),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Me'));
        await tester.pumpAndSettle();
        expect(find.text('Asha Rao'), findsOneWidget);
        expect(find.text('asha@acme.test'), findsOneWidget);
        await openAttendanceTab(tester, platform);
        final button = find.text('Attendance calendar');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(find.text('December 2026'), findsOneWidget);
        // The day details and the calendar legend.
        expect(find.text('Present'), findsNWidgets(2));
        expect(find.text('09:00'), findsOneWidget);
        expect(find.text('17:30'), findsOneWidget);
        final previous = platform == TargetPlatform.iOS
            ? find.byIcon(CupertinoIcons.chevron_back).last
            : find.byTooltip('Previous month');
        await tester.tap(previous);
        await tester.pumpAndSettle();
        expect(find.text('November 2026'), findsOneWidget);
        expect(find.text('17:30'), findsNothing);
        await tester.tap(find.text('6'));
        await tester.pumpAndSettle();
        expect(find.text('Founders Day'), findsOneWidget);
        expect(calendarMonths, ['12', '11']);
      },
    );

    testWidgets('renders ${platform.name} sign-in controls', (tester) async {
      final controller = AttendanceController(
        api(
          MockClient((_) async {
            fail('A logged-out launch does not need the API.');
          }),
          MemorySession(),
        ),
      );
      await tester.pumpWidget(
        AttendanceApp(controller: controller, platform: platform),
      );
      await tester.pumpAndSettle();
      expect(find.text('Continue with email'), findsOneWidget);
      expect(
        find.byType(
          platform == TargetPlatform.iOS ? CupertinoTextField : TextField,
        ),
        findsOneWidget,
      );
      expect(find.byType(EiWordmark), findsOneWidget);
    });
  }
}
