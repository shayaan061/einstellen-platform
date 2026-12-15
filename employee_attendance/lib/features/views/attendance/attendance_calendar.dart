import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:employee_attendance/core/network/platform_api.dart';
import 'package:employee_attendance/core/widgets/ei_design.dart';
import 'package:employee_attendance/models/attendance.dart';
import 'package:employee_attendance/theme/ei_theme.dart';

import 'attendance_correction.dart';

class AttendanceCalendar extends StatefulWidget {
  const AttendanceCalendar({
    super.key,
    required this.api,
    required this.companyName,
    required this.initialDate,
    required this.ios,
    required this.onSessionExpired,
  });

  final PlatformApi api;
  final String companyName;
  final DateTime initialDate;
  final bool ios;
  final VoidCallback onSessionExpired;

  @override
  State<AttendanceCalendar> createState() => _AttendanceCalendarState();
}

class _AttendanceCalendarState extends State<AttendanceCalendar> {
  late DateTime _month;
  late int? _selectedDay;
  late Future<AttendanceMonth> _days;
  String? _notice;

  bool get _ios => widget.ios;

  @override
  void initState() {
    super.initState();
    final date = widget.initialDate;
    _month = DateTime(date.year, date.month);
    _selectedDay = date.day;
    _loadMonth();
  }

  void _loadMonth() {
    final month = _month;
    final request = widget.api.calendarMonth(month);
    _days = request;
    unawaited(
      request.then<void>(
        (_) {},
        onError: (Object error, StackTrace _) {
          if (!mounted || _days != request || error is! PlatformFailure) return;
          if (error.isSessionExpired) {
            Navigator.of(context).popUntil((route) => route.isFirst);
            widget.onSessionExpired();
          }
        },
      ),
    );
  }

  void _move(int offset) {
    setState(() {
      _month = DateTime(_month.year, _month.month + offset);
      _selectedDay = null;
      _notice = null;
      _loadMonth();
    });
  }

  EiPalette get _palette => EiPalette.of(context, ios: _ios);

  @override
  Widget build(BuildContext context) {
    final palette = _palette;
    final body = SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: 32 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EiPageHeader(
            ios: _ios,
            title: 'Attendance calendar',
            eyebrow: 'ME',
            subtitle: 'Tap a day to see it or ask for a correction.',
            trailing: Flexible(
              child: EiPill(
                widget.companyName,
                height: 36,
                fontSize: 13,
                icon: _ios
                    ? CupertinoIcons.building_2_fill
                    : Icons.business_rounded,
                background: const Color(0x14ffffff),
                foreground: Ei.onNavySoft,
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: FutureBuilder<AttendanceMonth>(
                  future: _days,
                  builder: (context, snapshot) {
                    final loading =
                        snapshot.connectionState != ConnectionState.done;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        EiCard(
                          ios: _ios,
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _monthNavigation(context),
                              const SizedBox(height: 14),
                              if (loading)
                                Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Center(
                                    child: _ios
                                        ? const CupertinoActivityIndicator()
                                        : const CircularProgressIndicator(),
                                  ),
                                )
                              else if (snapshot.hasError)
                                _loadError(snapshot.error)
                              else
                                _grid(context, snapshot.requireData),
                            ],
                          ),
                        ),
                        if (!loading && !snapshot.hasError) ...[
                          const SizedBox(height: 12),
                          if (_selectedDay case final day?)
                            _details(context, day, snapshot.requireData)
                          else
                            EiCard(
                              ios: _ios,
                              child: Text(
                                'Select a day to view attendance.',
                                style: _mutedStyle(context),
                              ),
                            ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return _ios
        ? CupertinoPageScaffold(backgroundColor: palette.canvas, child: body)
        : Scaffold(backgroundColor: palette.canvas, body: body);
  }

  Widget _monthNavigation(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            DateFormat.yMMMM().format(_month),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: _palette.text,
            ),
          ),
        ),
        _arrow('Previous month', previous: true, onPressed: () => _move(-1)),
        const SizedBox(width: 4),
        _arrow('Next month', previous: false, onPressed: () => _move(1)),
      ],
    ),
  );

  Widget _arrow(
    String label, {
    required bool previous,
    required VoidCallback onPressed,
  }) {
    final palette = _palette;
    if (_ios) {
      return Semantics(
        label: label,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: onPressed,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: palette.chip,
              shape: BoxShape.circle,
            ),
            child: Icon(
              previous
                  ? CupertinoIcons.chevron_back
                  : CupertinoIcons.chevron_forward,
              size: 16,
              color: palette.text,
            ),
          ),
        ),
      );
    }
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: palette.chip,
        foregroundColor: palette.text,
        fixedSize: const Size(36, 36),
        minimumSize: const Size(36, 36),
        padding: EdgeInsets.zero,
      ),
      icon: Icon(
        previous ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
        size: 20,
      ),
    );
  }

  Widget _loadError(Object? error) {
    final message = error is PlatformFailure
        ? error.message
        : 'Could not load attendance.';
    void retry() => setState(_loadMonth);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(liveRegion: true, child: Text(message)),
        if (_ios)
          CupertinoButton(onPressed: retry, child: const Text('Try again'))
        else
          TextButton(onPressed: retry, child: const Text('Try again')),
      ],
    );
  }

  Widget _grid(BuildContext context, AttendanceMonth month) {
    final days = month.days;
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final offset = _month.weekday - DateTime.monday;
    final length = DateTime(_month.year, _month.month + 1, 0).day;
    final today = month.today ?? DateUtils.dateOnly(DateTime.now());
    final codes = <String>{for (final day in days.values) _dayStatus(day).short}
      ..remove('');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (final name in weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      name,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _palette.muted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: 52,
            mainAxisSpacing: 5,
            crossAxisSpacing: 5,
          ),
          itemCount: offset + length,
          itemBuilder: (context, index) {
            final number = index - offset + 1;
            if (number < 1) return const SizedBox.shrink();
            final date = DateTime(_month.year, _month.month, number);
            return _dayCell(
              context,
              number,
              days[number],
              isToday: DateUtils.isSameDay(date, today),
            );
          },
        ),
        if (codes.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(height: 1, color: _palette.line),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                for (final entry in _legend.entries)
                  if (codes.contains(entry.key))
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _codeBadge(entry.key, small: true),
                        const SizedBox(width: 5),
                        Text(
                          entry.value,
                          style: TextStyle(fontSize: 12, color: _palette.muted),
                        ),
                      ],
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static const _legend = {
    'P': 'Present',
    'HD': 'Half day',
    'A': 'Absent',
    'MP': 'Missed check-out',
    'L': 'Leave',
    '½L': 'Half-day leave',
    'H': 'Holiday',
    'WO': 'Weekly off',
    'OD': 'On duty',
    'WFH': 'Work from home',
    'LOP': 'Loss of pay',
    'IN': 'Checked in',
  };

  Widget _codeBadge(String code, {bool small = false}) {
    final tone = _tone(code);
    return Container(
      constraints: BoxConstraints(minWidth: small ? 20 : 44),
      height: small ? 18 : 44,
      padding: EdgeInsets.symmetric(horizontal: small ? 4 : 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone?.$1 ?? const Color(0x1affffff),
        borderRadius: BorderRadius.circular(small ? 5 : 14),
      ),
      child: Text(
        code,
        style: TextStyle(
          fontSize: small ? 9 : 13,
          fontWeight: FontWeight.w700,
          color: tone?.$2 ?? Colors.white,
        ),
      ),
    );
  }

  (Color, Color)? _tone(String code) => switch (code) {
    'P' || 'IN' => Ei.present,
    'HD' => Ei.halfDay,
    'A' || 'LOP' => Ei.absent,
    'MP' => Ei.missed,
    'L' || '½L' || 'WFH' => Ei.leave,
    'H' => Ei.holiday,
    'WO' => Ei.weeklyOff,
    'OD' => Ei.onDuty,
    _ => null,
  };

  Widget _dayCell(
    BuildContext context,
    int number,
    AttendanceDay? day, {
    required bool isToday,
  }) {
    final palette = _palette;
    final selected = number == _selectedDay;
    final statusCode = _dayStatus(day).short;
    final tone = _tone(statusCode);
    var background = palette.surface;
    var foreground = palette.text;
    Border border = Border.all(color: palette.line);
    if (tone != null) {
      background = palette.dark ? tone.$2.withValues(alpha: .28) : tone.$1;
      foreground = palette.dark ? tone.$1 : tone.$2;
      border = Border.all(color: Colors.transparent);
    }
    if (isToday) border = Border.all(color: palette.primary, width: 2);
    if (selected) {
      background = Ei.navy;
      foreground = Colors.white;
      border = Border.all(color: Ei.navy, width: 2);
    }
    final radius = BorderRadius.circular(12);
    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: radius,
        border: border,
      ),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 6, 0, 5),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$number',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
              ),
              Text(
                statusCode.isEmpty && isToday && !selected ? '•' : statusCode,
                style: TextStyle(
                  fontSize: statusCode.isEmpty ? 14 : 9,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .2,
                  color: selected && tone != null
                      ? Ei.lime
                      : statusCode.isEmpty
                      ? Ei.limeDeep
                      : foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    void select() => setState(() {
      if (_selectedDay != number) _notice = null;
      _selectedDay = number;
    });
    return Semantics(
      label:
          '${DateFormat.yMMMMEEEEd().format(DateTime(_month.year, _month.month, number))}, ${_statusLabel(day)}${isToday ? ', today' : ''}',
      selected: selected,
      button: true,
      child: _ios
          ? CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: select,
              child: content,
            )
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: select,
                child: content,
              ),
            ),
    );
  }

  Widget _details(BuildContext context, int number, AttendanceMonth month) {
    final date = DateTime(_month.year, _month.month, number);
    final day = month.days[number];
    final worked = day?.workedMinutes ?? 0;
    final today = month.today ?? DateUtils.dateOnly(DateTime.now());
    final window = month.correctionWindow;
    final oldest = window == null
        ? null
        : DateTime(today.year, today.month, today.day - window);
    final pending = month.pendingCorrection(
      DateFormat('yyyy-MM-dd').format(date),
    );
    final restriction = switch (day?.status) {
      'not_employed' || 'not_tracked' => _statusLabel(day),
      _ when date.isAfter(today) =>
        'You can request corrections for today or earlier.',
      _ when pending != null =>
        'A correction for this day is awaiting approval.',
      _ when month.locked => 'This month is locked for payroll.',
      _ when oldest != null && date.isBefore(oldest) =>
        'Ask HR about corrections more than $window days old.',
      _ => null,
    };
    final code = _dayStatus(day).short;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Ei.navy,
          borderRadius: BorderRadius.circular(22),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _codeBadge(code.isEmpty ? '–' : code),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat.yMMMMd().format(date),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Ei.onNavyMuted,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          _statusLabel(day),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (day?.firstIn case final String time)
                _detailRow('First check-in', time),
              if (day?.lastOut case final String time)
                _detailRow('Latest checkout', time),
              if (worked > 0)
                _detailRow(
                  'Worked',
                  worked >= 60
                      ? '${worked ~/ 60}h ${worked % 60}m'
                      : '${worked}m',
                ),
              if (_notice case final notice?) ...[
                const SizedBox(height: 12),
                Text(notice, style: const TextStyle(color: Ei.onNavySoft)),
              ],
              if (restriction != null && _notice == null) ...[
                const SizedBox(height: 12),
                Text(
                  restriction,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.38,
                    color: Color(0xffc9d1e1),
                  ),
                ),
              ],
              if (restriction == null) ...[
                const SizedBox(height: 14),
                EiButton(
                  ios: _ios,
                  label: 'Request a correction',
                  height: 44,
                  fontSize: 14,
                  background: Ei.lime,
                  foreground: Ei.navy,
                  onPressed: () => _correct(date, day),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _correct(DateTime date, AttendanceDay? day) async {
    Widget screen(BuildContext context) => AttendanceCorrectionScreen(
      api: widget.api,
      ios: _ios,
      date: date,
      day: day,
      onSessionExpired: widget.onSessionExpired,
    );
    final message = await Navigator.of(context).push<String>(
      _ios
          ? CupertinoPageRoute<String>(builder: screen)
          : MaterialPageRoute<String>(builder: screen),
    );
    if (message == null || !mounted) return;
    setState(() {
      _notice = message;
      _loadMonth();
    });
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: Color(0xffc9d1e1))),
        ),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );

  TextStyle? _mutedStyle(BuildContext context) => _ios
      ? TextStyle(
          color: CupertinoDynamicColor.resolve(
            CupertinoColors.secondaryLabel,
            context,
          ),
        )
      : Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
}

({String label, String short}) _dayStatus(AttendanceDay? day) =>
    switch (day?.status) {
      'present' => (label: 'Present', short: 'P'),
      'on_duty' => (label: 'On duty', short: 'OD'),
      'wfh' => (label: 'Work from home', short: 'WFH'),
      'lop' => (label: 'Loss of pay', short: 'LOP'),
      'half_day' => (label: 'Half day', short: 'HD'),
      'absent' => (label: 'Absent', short: 'A'),
      'missed_punch' => (label: 'Missed checkout', short: 'MP'),
      'leave' => (label: 'Leave', short: 'L'),
      'half_leave' => (label: 'Half-day leave', short: '½L'),
      'holiday' => (label: 'Holiday', short: 'H'),
      'weekly_off' => (label: 'Weekly off', short: 'WO'),
      'not_employed' => (label: 'Not employed', short: ''),
      'not_tracked' => (label: 'Before attendance started', short: ''),
      'working' => (label: 'Checked in', short: 'IN'),
      'not_in' => (label: 'Not checked in', short: ''),
      'upcoming' => (label: 'Upcoming', short: ''),
      _ => (label: 'No attendance recorded', short: ''),
    };

String _statusLabel(AttendanceDay? day) {
  if (day?.holiday case final String name
      when day?.status == 'holiday' && name.isNotEmpty) {
    return name;
  }
  if (day?.leaveName case final String name when name.isNotEmpty) {
    return day?.status == 'half_leave' ? 'Half-day $name' : name;
  }
  return _dayStatus(day).label;
}
