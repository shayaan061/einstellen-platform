import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'attendance_correction.dart';
import 'employee_action_button.dart';
import 'platform_api.dart';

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

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.companyName, style: _mutedStyle(context)),
                const SizedBox(height: 10),
                _monthNavigation(context),
                const SizedBox(height: 12),
                FutureBuilder<AttendanceMonth>(
                  future: _days,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: _ios
                              ? const CupertinoActivityIndicator()
                              : const CircularProgressIndicator(),
                        ),
                      );
                    }
                    if (snapshot.hasError) return _loadError(snapshot.error);
                    return _monthView(context, snapshot.requireData);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return _ios
        ? CupertinoPageScaffold(
            navigationBar: const CupertinoNavigationBar(
              middle: Text('Attendance calendar'),
            ),
            backgroundColor: CupertinoTheme.of(context).scaffoldBackgroundColor,
            child: body,
          )
        : Scaffold(
            appBar: AppBar(title: const Text('Attendance calendar')),
            body: body,
          );
  }

  Widget _monthNavigation(BuildContext context) => Row(
    children: [
      _arrow('Previous month', previous: true, onPressed: () => _move(-1)),
      Expanded(
        child: Text(
          DateFormat.yMMMM().format(_month),
          textAlign: TextAlign.center,
          style: _titleStyle(context),
        ),
      ),
      _arrow('Next month', previous: false, onPressed: () => _move(1)),
    ],
  );

  Widget _arrow(
    String label, {
    required bool previous,
    required VoidCallback onPressed,
  }) {
    if (_ios) {
      return Semantics(
        label: label,
        child: CupertinoButton(
          padding: const EdgeInsets.all(10),
          onPressed: onPressed,
          child: Icon(
            previous
                ? CupertinoIcons.chevron_back
                : CupertinoIcons.chevron_forward,
          ),
        ),
      );
    }
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: Icon(
        previous ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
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

  Widget _monthView(BuildContext context, AttendanceMonth month) {
    final days = month.days;
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final offset = _month.weekday - DateTime.monday;
    final length = DateTime(_month.year, _month.month + 1, 0).day;
    final day = _selectedDay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final name in weekdays)
              Expanded(
                child: Center(child: Text(name, style: _mutedStyle(context))),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: 51,
            mainAxisSpacing: 3,
            crossAxisSpacing: 3,
          ),
          itemCount: offset + length,
          itemBuilder: (context, index) {
            final number = index - offset + 1;
            if (number < 1) return const SizedBox.shrink();
            return _dayCell(context, number, days[number]);
          },
        ),
        const SizedBox(height: 20),
        if (day == null)
          Text('Select a day to view attendance.', style: _mutedStyle(context))
        else
          _details(context, day, month),
      ],
    );
  }

  Widget _dayCell(BuildContext context, int number, AttendanceDay? day) {
    final selected = number == _selectedDay;
    final statusCode = _dayStatus(day).short;
    final accent = _ios
        ? CupertinoDynamicColor.resolve(
            CupertinoTheme.of(context).primaryColor,
            context,
          )
        : Theme.of(context).colorScheme.primary;
    final surface = _ios
        ? CupertinoDynamicColor.resolve(
            CupertinoColors.secondarySystemGroupedBackground,
            context,
          )
        : Theme.of(context).colorScheme.surfaceContainerLow;
    final border = BorderRadius.circular(10);
    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: border,
        border: selected ? Border.all(color: accent, width: 2) : null,
      ),
      child: Center(
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$number',
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (statusCode.isNotEmpty)
                Text(
                  statusCode,
                  style: TextStyle(
                    fontSize: 10,
                    color: _statusColor(context, day?.status),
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
          '${DateFormat.yMMMMEEEEd().format(DateTime(_month.year, _month.month, number))}, ${_statusLabel(day)}',
      selected: selected,
      button: true,
      child: _ios
          ? CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: select,
              child: content,
            )
          : InkWell(borderRadius: border, onTap: select, child: content),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(DateFormat.yMMMMd().format(date), style: _titleStyle(context)),
        const SizedBox(height: 5),
        Text(
          _statusLabel(day),
          style: TextStyle(color: _statusColor(context, day?.status)),
        ),
        if (day?.firstIn case final String time)
          _detailRow('First check-in', time),
        if (day?.lastOut case final String time)
          _detailRow('Latest checkout', time),
        if (worked > 0)
          _detailRow(
            'Worked',
            worked >= 60 ? '${worked ~/ 60}h ${worked % 60}m' : '${worked}m',
          ),
        const SizedBox(height: 14),
        if (_notice case final notice?)
          Semantics(liveRegion: true, child: Text(notice)),
        if (restriction != null && _notice == null)
          Text(restriction, style: _mutedStyle(context)),
        if (restriction == null)
          EmployeeActionButton(
            label: 'Request a correction',
            ios: _ios,
            icon: _ios ? CupertinoIcons.pencil : Icons.edit_calendar_outlined,
            onPressed: () => _correct(date, day),
          ),
      ],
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
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(value),
      ],
    ),
  );

  TextStyle? _titleStyle(BuildContext context) => _ios
      ? CupertinoTheme.of(context).textTheme.navTitleTextStyle
      : Theme.of(context).textTheme.titleLarge;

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

  Color _statusColor(BuildContext context, String? status) {
    final color = switch (status) {
      'present' || 'working' || 'on_duty' => CupertinoColors.activeGreen,
      'absent' || 'missed_punch' || 'lop' => CupertinoColors.systemRed,
      'half_day' => CupertinoColors.systemOrange,
      'leave' ||
      'half_leave' ||
      'wfh' ||
      'holiday' => CupertinoColors.systemIndigo,
      _ => CupertinoColors.secondaryLabel,
    };
    return _ios
        ? CupertinoDynamicColor.resolve(color, context)
        : status == 'absent' || status == 'missed_punch' || status == 'lop'
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.onSurfaceVariant;
  }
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
