import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;

class Company {
  const Company(this.id, this.name);

  final String id;
  final String name;
}

class PlatformAccount {
  PlatformAccount(Json data)
    : email = (data['email'] as String? ?? '').trim(),
      name = [data['first_name'], data['last_name']]
          .whereType<String>()
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .join(' ');

  final String email;
  final String name;
}

class PlatformSession {
  PlatformSession(Json data)
    : account = PlatformAccount(data['account'] as Json? ?? const {}),
      companies = [
        for (final item in data['tenants'] as List)
          Company(item['id'] as String, item['name'] as String),
      ],
      activeId = (data['active'] as Json?)?['tenant_id'] as String?,
      _scope = data['active'] as Json? ?? const {};

  final PlatformAccount account;
  final List<Company> companies;
  final String? activeId;
  final Json _scope;

  bool permits(String module, {String? feature}) =>
      (_scope['modules'] as List?)?.contains(module) == true &&
      (_scope['permissions'] as List?)?.contains('$module.self_service') ==
          true &&
      (_scope['features_off'] as List?)?.contains(feature) != true;

  bool get canAttend =>
      !_scope.containsKey('permissions') ||
      permits('hrms', feature: 'hrms.attendance');

  Company? get active =>
      companies.where((item) => item.id == activeId).firstOrNull;
}

class Attendance {
  Attendance(Json status, [List<dynamic> days = const []])
    : checkedIn = status['checked_in'] as bool,
      enabled = status['web_checkin'] as bool? ?? true,
      locked = status['locked'] as bool? ?? false,
      timezone = status['timezone'] as String,
      date = status['date'] as String {
    final punches = (status['punches'] as List).cast<Json>();
    activity = [
      for (final punch in punches)
        if (punch['at'] case final String at)
          (at: at, checkedOut: punch['direction'] == 'out'),
    ];
    final shift = status['shift'] as Json?;
    shiftName = shift?['name'] as String?;
    scheduledMinutes = ((shift?['hours'] as num? ?? 0) * 60).round();
    final firstIn = punches.where((p) => p['direction'] != 'out').firstOrNull;
    final day = status['day'] as Json?;
    final lastOut = punches.where((p) => p['direction'] == 'out').lastOrNull;
    final history = days.cast<Json>().where((d) {
      final day = d['date'] as String;
      return day.compareTo(date) <= 0 &&
          d['first_in'] != null &&
          d['last_out'] != null;
    }).lastOrNull;
    final record = checkedIn ? day : history;
    checkInTime = (firstIn?['at'] ?? record?['first_in']) as String?;
    checkOutTime = checkedIn
        ? null
        : (lastOut?['at'] ?? history?['last_out']) as String?;
    recordedDate = punches.isNotEmpty || checkedIn
        ? date
        : history?['date'] as String? ?? date;
    workedMinutes = checkedIn
        ? (status['worked_so_far'] as num?)?.toInt()
        : (day?['worked_minutes'] as num?)?.toInt() ??
              (status['worked_so_far'] as num?)?.toInt();
    if (checkedIn && workedMinutes != null) _elapsed.start();
  }

  final bool checkedIn;
  final bool enabled;
  final bool locked;
  final String timezone;
  final String date;
  late final String? checkInTime;
  late final String? checkOutTime;
  late final String recordedDate;
  late final String? shiftName;
  late final int scheduledMinutes;
  late final int? workedMinutes;
  late final List<({String at, bool checkedOut})> activity;
  final _elapsed = Stopwatch();

  Duration? get workDuration => workedMinutes == null
      ? null
      : Duration(minutes: workedMinutes!) + _elapsed.elapsed;

  bool get canPunch => enabled && (!locked || checkedIn);

  bool samePunches(Attendance other) =>
      checkedIn == other.checkedIn &&
      recordedDate == other.recordedDate &&
      checkInTime == other.checkInTime &&
      checkOutTime == other.checkOutTime;
}

class AttendanceDay {
  AttendanceDay(Json data)
    : date = DateTime.parse(data['date'] as String),
      status = data['status'] as String,
      firstIn = data['first_in'] as String?,
      lastOut = data['last_out'] as String?,
      workedMinutes = data['worked_minutes'] as int? ?? 0,
      holiday = data['holiday'] as String?,
      leaveName = (data['leave'] as Json?)?['name'] as String?;

  final DateTime date;
  final String status;
  final String? firstIn;
  final String? lastOut;
  final int workedMinutes;
  final String? holiday;
  final String? leaveName;
}

class AttendanceMonth {
  AttendanceMonth(Json data)
    : days = {
        for (final day in (data['days'] as List? ?? const []).cast<Json>().map(
          AttendanceDay.new,
        ))
          day.date.day: day,
      },
      corrections = (data['corrections'] as List? ?? const []).cast<Json>(),
      today = DateTime.tryParse(
        (data['now'] as Json?)?['date'] as String? ?? '',
      ),
      correctionWindow = data['correction_window_days'] as int?,
      locked = data['locked'] is Json;

  final Map<int, AttendanceDay> days;
  final List<Json> corrections;
  final DateTime? today;
  final int? correctionWindow;
  final bool locked;

  Json? pendingCorrection(String date) => corrections
      .where((row) => row['date'] == date && row['status'] == 'pending')
      .firstOrNull;
}

class WorkLocation {
  const WorkLocation(this.latitude, this.longitude, this.accuracy);

  final double latitude;
  final double longitude;
  final double accuracy;

  Json toJson() => {'lat': latitude, 'lng': longitude, 'accuracy': accuracy};
}

class PlatformFailure implements Exception {
  const PlatformFailure(this.message, {this.status, this.code});

  final String message;
  final int? status;
  final String? code;

  bool get isSessionExpired =>
      status == 401 || code == 'NOT_AUTHENTICATED' || code == 'SESSION_EXPIRED';
}

abstract interface class SessionStore {
  Future<String?> read();
  Future<void> write(String? value);
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore(Uri server) : _key = 'platform.session.${server.origin}';

  final String _key;
  final _storage = const FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String? value) => value == null
      ? _storage.delete(key: _key)
      : _storage.write(key: _key, value: value);
}

class PlatformApi {
  PlatformApi(this.server, this._client, this._store);

  static const _sessionCookie = 'sessionid';
  static const _csrfCookie = 'csrftoken';

  final Uri server;
  final http.Client _client;
  final SessionStore _store;
  final _cookies = <String, String>{};

  static Uri configuredServer() {
    const buildUrl = String.fromEnvironment('PLATFORM_API_URL');
    const allowLocalProfile = bool.fromEnvironment('ALLOW_LOCAL_PLATFORM');
    final allowHttp = kDebugMode || (kProfileMode && allowLocalProfile);
    final launchUrl = kProfileMode && allowLocalProfile
        ? Platform.environment['EINSTELLEN_LOCAL_PLATFORM_URL']
        : null;
    final url = launchUrl ?? buildUrl;
    final fallback = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:8000'
        : 'http://127.0.0.1:8000';
    final server = Uri.parse(url.isEmpty ? fallback : url);
    if (server.host.isEmpty ||
        (server.scheme != 'https' && (!allowHttp || server.scheme != 'http')) ||
        server.userInfo.isNotEmpty ||
        (server.path.isNotEmpty && server.path != '/') ||
        server.hasQuery ||
        server.hasFragment) {
      throw const FormatException(
        'Set PLATFORM_API_URL to the Platform origin. HTTPS is required for release builds.',
      );
    }
    return server;
  }

  Future<bool> restore() async {
    final stored = await _store.read();
    if (stored == null) return false;
    final data = jsonDecode(stored) as Json;
    for (final name in [_sessionCookie, _csrfCookie]) {
      if (data[name] case final String value) _cookies[name] = value;
    }
    return _cookies.containsKey(_sessionCookie);
  }

  Future<void> clear() async {
    _cookies.clear();
    await _store.write(null);
  }

  Future<void> requestCode(String email) async {
    await _send('auth/code/', body: {'email': email});
  }

  Future<Json> verifyCode(String email, String code) =>
      _send('auth/verify/', body: {'email': email, 'code': code});

  Future<Json> verifyMfa(String code) =>
      _send('auth/mfa/', body: {'code': code});

  Future<PlatformSession?> session() async {
    final data = await _send('session/');
    return data.isEmpty ? null : PlatformSession(data);
  }

  Future<PlatformSession> selectCompany(String id) async =>
      PlatformSession(await _send('session/tenant/', body: {'tenant_id': id}));

  Future<Json> _attendanceMonth([DateTime? month]) => _send(
    'hrms/me/attendance/',
    query: month == null
        ? null
        : {'year': '${month.year}', 'month': '${month.month}'},
  );

  Future<Map<int, AttendanceDay>> calendar(DateTime month) async {
    return (await calendarMonth(month)).days;
  }

  Future<AttendanceMonth> calendarMonth(DateTime month) async =>
      AttendanceMonth(await _attendanceMonth(month));

  Future<Json> requestCorrection(Json values) =>
      _send('hrms/me/attendance/corrections/', body: values);

  Future<Attendance> attendance({String? previousShiftDate}) async {
    final data = await _attendanceMonth();
    final status = data['now'] as Json;
    final result = Attendance(status, data['days'] as List? ?? const []);
    if (!result.checkedIn && result.checkOutTime == null) {
      final day = DateTime.parse(result.date);
      final previous = previousShiftDate == null
          ? day.subtract(const Duration(days: 1))
          : DateTime.parse(previousShiftDate);
      if (previous.month != day.month) {
        final history = await _attendanceMonth(previous);
        return Attendance(status, history['days'] as List? ?? const []);
      }
    }
    return result;
  }

  Future<Attendance> punch(bool checkIn, WorkLocation? location) async {
    final data = await _send(
      'hrms/me/attendance/punch/',
      body: {
        'direction': checkIn ? 'in' : 'out',
        'mobile': true,
        ...?location?.toJson(),
      },
    );
    return Attendance(data);
  }

  Future<void> logout() async {
    try {
      await _send(
        'auth/logout/',
        body: {},
        timeout: const Duration(seconds: 4),
      );
    } finally {
      await clear();
    }
  }

  void close() => _client.close();

  Future<dynamic> employee(
    String path, {
    String? method,
    Json? body,
    Map<String, String>? query,
  }) => _sendValue(path, method: method, body: body, query: query);

  Future<Uint8List> employeePdf(
    String path, {
    Map<String, String>? query,
  }) async => await _sendValue(path, query: query, pdf: true) as Uint8List;

  Future<Json> _send(
    String path, {
    Json? body,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 12),
  }) async =>
      await _sendValue(path, body: body, query: query, timeout: timeout)
          as Json;

  Future<dynamic> _sendValue(
    String path, {
    String? method,
    Json? body,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 12),
    bool pdf = false,
  }) async {
    final verb = method ?? (body == null ? 'GET' : 'POST');
    final writes = verb != 'GET';
    try {
      if (writes && !_cookies.containsKey(_csrfCookie)) {
        await _send('auth/csrf/', timeout: timeout);
        if (!_cookies.containsKey(_csrfCookie)) {
          throw const PlatformFailure(
            'Platform did not start a secure sign-in session.',
          );
        }
      }
      final uri = server.resolve('/v1/$path').replace(queryParameters: query);
      final request = http.Request(verb, uri)
        ..followRedirects = false
        ..headers['Accept'] = pdf
            ? 'application/pdf, application/json'
            : 'application/json';
      if (_cookies.isNotEmpty) {
        request.headers['Cookie'] = _cookies.entries
            .map((e) => '${e.key}=${e.value}')
            .join('; ');
      }
      if (writes) {
        request.headers.addAll({
          'Content-Type': 'application/json',
          'X-CSRFToken': _cookies[_csrfCookie]!,
          'Origin': server.origin,
        });
        if (body != null) request.body = jsonEncode(body);
      }

      final response = await (() async {
        final stream = await _client.send(request);
        return http.Response.fromStream(stream);
      })().timeout(timeout);

      final oldCookies = Map.of(_cookies);
      for (final value
          in response.headersSplitValues['set-cookie'] ?? const <String>[]) {
        final cookie = Cookie.fromSetCookieValue(value);
        if (cookie.name != _sessionCookie && cookie.name != _csrfCookie) {
          continue;
        }
        if (cookie.value.isEmpty ||
            (cookie.maxAge ?? 1) <= 0 ||
            (cookie.expires?.isBefore(DateTime.now()) ?? false)) {
          _cookies.remove(cookie.name);
        } else {
          _cookies[cookie.name] = cookie.value;
        }
      }
      if (!mapEquals(_cookies, oldCookies) &&
          (_cookies.containsKey(_sessionCookie) ||
              oldCookies.containsKey(_sessionCookie))) {
        await _store.write(
          _cookies.containsKey(_sessionCookie) ? jsonEncode(_cookies) : null,
        );
      }

      final success = response.statusCode >= 200 && response.statusCode < 300;
      final isJson =
          response.headers['content-type']?.contains('application/json') ??
          false;
      final data = isJson && response.bodyBytes.isNotEmpty
          ? jsonDecode(utf8.decode(response.bodyBytes))
          : <String, dynamic>{};
      if (!success) {
        final error = data is Json ? data['error'] as Json? : null;
        final code = error?['code'] as String?;
        throw PlatformFailure(
          error?['message'] as String? ??
              (response.statusCode == 429
                  ? 'Too many requests. Wait a moment and try again.'
                  : 'Platform could not complete this request.'),
          code: code,
          status: response.statusCode,
        );
      }
      if (pdf) {
        if (response.headers['content-type']?.startsWith('application/pdf') ==
                true &&
            response.bodyBytes.isNotEmpty) {
          return response.bodyBytes;
        }
        throw const PlatformFailure('Platform did not return a PDF document.');
      }
      if (response.bodyBytes.isNotEmpty && !isJson) {
        throw const PlatformFailure(
          'Platform returned an unexpected response. Check the API URL.',
        );
      }
      return data;
    } on TimeoutException {
      throw const PlatformFailure(
        'Platform took too long to respond. Check your connection.',
      );
    } on IOException {
      throw const PlatformFailure(
        'Cannot reach Platform. Check your connection.',
      );
    } on http.ClientException {
      throw const PlatformFailure(
        'Cannot reach Platform. Check your connection.',
      );
    } on FormatException {
      throw const PlatformFailure(
        'Platform returned an unexpected response. Try again.',
      );
    }
  }
}
