import 'package:employee_attendance/core/network/json.dart';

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
