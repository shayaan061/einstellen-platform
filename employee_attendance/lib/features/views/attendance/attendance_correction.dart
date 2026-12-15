import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:employee_attendance/core/network/json.dart';
import 'package:employee_attendance/core/network/platform_api.dart';
import 'package:employee_attendance/models/attendance.dart';

class AttendanceCorrectionScreen extends StatefulWidget {
  const AttendanceCorrectionScreen({
    super.key,
    required this.api,
    required this.ios,
    required this.date,
    required this.day,
    required this.onSessionExpired,
  });

  final PlatformApi api;
  final bool ios;
  final DateTime date;
  final AttendanceDay? day;
  final VoidCallback onSessionExpired;

  @override
  State<AttendanceCorrectionScreen> createState() =>
      _AttendanceCorrectionScreenState();
}

class _AttendanceCorrectionScreenState
    extends State<AttendanceCorrectionScreen> {
  static const _reasons = [
    'Forgot to check in',
    'Forgot to check out',
    'Time recorded incorrectly',
    'Other',
  ];

  late final _recordedIn = _parseTime(widget.day?.firstIn);
  late final _recordedOut = _parseTime(widget.day?.lastOut);
  late TimeOfDay? _in = _recordedIn;
  late TimeOfDay? _out = _recordedOut;
  late final _date = DateFormat('yyyy-MM-dd').format(widget.date);
  final _notes = TextEditingController();
  String? _reason;
  String? _error;
  Json? _unconfirmed;
  bool _busy = false;

  bool get _ios => widget.ios;
  bool get _hasChanges => _in != _recordedIn || _out != _recordedOut;
  bool get _canEdit => !_busy && _unconfirmed == null;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  TimeOfDay? _parseTime(String? value) {
    final match = value == null
        ? null
        : RegExp(r'^([01][0-9]|2[0-3]):([0-5][0-9])').firstMatch(value);
    return match == null
        ? null
        : TimeOfDay(hour: int.parse(match[1]!), minute: int.parse(match[2]!));
  }

  String? _apiTime(TimeOfDay? time) => time == null
      ? null
      : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime(bool checkIn) async {
    final initial = (checkIn ? _in : _out) ?? TimeOfDay.now();
    final chosen = _ios
        ? await _cupertinoTimePicker(
            initial,
            checkIn ? 'Check-in time' : 'Checkout time',
          )
        : await showTimePicker(
            context: context,
            initialTime: initial,
            helpText: checkIn ? 'Check-in time' : 'Checkout time',
          );
    if (!mounted || chosen == null) return;
    setState(() {
      if (checkIn) {
        _in = chosen;
      } else {
        _out = chosen;
      }
      _error = null;
    });
  }

  Future<TimeOfDay?> _cupertinoTimePicker(TimeOfDay initial, String title) {
    var selected = initial;
    return showCupertinoModalPopup<TimeOfDay>(
      context: context,
      builder: (context) => CupertinoPopupSurface(
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CupertinoButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  Expanded(child: Text(title, textAlign: TextAlign.center)),
                  CupertinoButton(
                    onPressed: () => Navigator.of(context).pop(selected),
                    child: const Text('Done'),
                  ),
                ],
              ),
              SizedBox(
                height: 210,
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.time,
                  initialDateTime: DateTime(
                    2000,
                    1,
                    1,
                    initial.hour,
                    initial.minute,
                  ),
                  use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
                  onDateTimeChanged: (date) =>
                      selected = TimeOfDay.fromDateTime(date),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_canEdit || !_hasChanges || _reason == null) return;
    final notes = _notes.text.trim();
    if (_reason == 'Other' && notes.isEmpty) {
      setState(() => _error = 'Add a short explanation for the correction.');
      return;
    }
    final reason = _reason == 'Other'
        ? notes
        : notes.isEmpty
        ? _reason!
        : '$_reason. $notes';
    final request = {
      'date': _date,
      'in_time': _apiTime(_in),
      'out_time': _apiTime(_out),
      'reason': reason,
    };
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.api.requestCorrection(request);
      if (mounted) _finished(result);
    } on PlatformFailure catch (error) {
      if (!mounted || _handleExpired(error)) return;
      if (error.status == null ||
          error.status! >= 500 ||
          error.code == 'PENDING_EXISTS') {
        _unconfirmed = request;
        await _checkRequest(request);
      } else {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final request = _unconfirmed;
    if (request == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _checkRequest(request);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkRequest(Json request) async {
    try {
      final month = await widget.api.calendarMonth(widget.date);
      if (!mounted) return;
      final saved = month.corrections
          .where(
            (item) =>
                item['date'] == _date &&
                item['in_time'] == request['in_time'] &&
                item['out_time'] == request['out_time'] &&
                item['reason'] == request['reason'] &&
                const {'pending', 'approved'}.contains(item['status']),
          )
          .firstOrNull;
      if (saved != null) {
        _finished(saved);
      } else if (month.pendingCorrection(_date) != null) {
        Navigator.of(
          context,
        ).pop('A correction for this day is already awaiting approval.');
      } else {
        setState(() {
          _unconfirmed = null;
          _error = 'Platform has no matching request. You can send it again.';
        });
      }
    } on PlatformFailure catch (error) {
      if (!mounted || _handleExpired(error)) return;
      setState(
        () => _error =
            'Could not confirm whether Platform saved the request. Check its status when you’re back online.',
      );
    }
  }

  bool _handleExpired(PlatformFailure error) {
    if (!error.isSessionExpired) return false;
    widget.onSessionExpired();
    Navigator.of(context).popUntil((route) => route.isFirst);
    return true;
  }

  void _finished(Json result) => Navigator.of(context).pop(
    result['status'] == 'approved'
        ? 'Correction approved.'
        : 'Correction sent for approval.',
  );

  String _displayTime(TimeOfDay? time) => time == null
      ? 'Not recorded'
      : DateFormat.jm().format(DateTime(2000, 1, 1, time.hour, time.minute));

  Widget _timeRow(
    String label,
    TimeOfDay? recorded,
    TimeOfDay? proposed,
    bool checkIn,
  ) {
    final value = proposed == null ? 'Set time' : _displayTime(proposed);
    final subtitle = 'Recorded: ${_displayTime(recorded)}';
    final action = _canEdit ? () => _pickTime(checkIn) : null;
    return _ios
        ? CupertinoListTile.notched(
            title: Text(label),
            subtitle: Text(subtitle),
            additionalInfo: Text(value),
            trailing: const CupertinoListTileChevron(),
            onTap: action,
          )
        : ListTile(
            title: Text(label),
            subtitle: Text(subtitle),
            trailing: Text(value),
            onTap: action,
          );
  }

  Widget _reasonPicker() {
    if (!_ios) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final reason in _reasons)
            ChoiceChip(
              label: Text(reason),
              selected: _reason == reason,
              onSelected: _canEdit
                  ? (_) => setState(() {
                      _reason = reason;
                      _error = null;
                    })
                  : null,
            ),
        ],
      );
    }
    return CupertinoListSection.insetGrouped(
      margin: EdgeInsets.zero,
      children: [
        for (final reason in _reasons)
          CupertinoListTile.notched(
            title: Text(reason),
            trailing: _reason == reason
                ? const Icon(CupertinoIcons.check_mark)
                : null,
            onTap: _canEdit
                ? () => setState(() {
                    _reason = reason;
                    _error = null;
                  })
                : null,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final times = [
      _timeRow('Check-in', _recordedIn, _in, true),
      _timeRow('Checkout', _recordedOut, _out, false),
    ];
    final detailLabel = _reason == 'Other'
        ? 'What happened?'
        : 'Add details (optional)';
    final label = _busy
        ? 'Checking with Platform…'
        : _unconfirmed != null
        ? 'Check request status'
        : 'Send for approval';
    final action = _busy
        ? null
        : _unconfirmed != null
        ? _verify
        : _hasChanges && _reason != null
        ? _save
        : null;
    final body = SafeArea(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  DateFormat.yMMMMEEEEd().format(widget.date),
                  style: _ios
                      ? CupertinoTheme.of(context).textTheme.navTitleTextStyle
                      : Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (_ios)
                  CupertinoListSection.insetGrouped(
                    margin: EdgeInsets.zero,
                    children: times,
                  )
                else
                  Card(
                    margin: EdgeInsets.zero,
                    child: Column(children: times),
                  ),
                const SizedBox(height: 18),
                const Text('Why are you correcting this day?'),
                const SizedBox(height: 8),
                _reasonPicker(),
                if (_reason != null) ...[
                  const SizedBox(height: 12),
                  if (_ios)
                    CupertinoTextField(
                      controller: _notes,
                      placeholder: detailLabel,
                      enabled: _canEdit,
                      minLines: 2,
                      maxLines: 3,
                      maxLength: 450,
                    )
                  else
                    TextField(
                      controller: _notes,
                      enabled: _canEdit,
                      minLines: 2,
                      maxLines: 3,
                      maxLength: 450,
                      decoration: InputDecoration(labelText: detailLabel),
                    ),
                ],
                if (_error case final error?) ...[
                  const SizedBox(height: 12),
                  Semantics(liveRegion: true, child: Text(error)),
                ],
                const SizedBox(height: 16),
                if (_ios)
                  CupertinoButton.filled(onPressed: action, child: Text(label))
                else
                  FilledButton(onPressed: action, child: Text(label)),
              ],
            ),
          ),
        ),
      ),
    );
    return PopScope(
      canPop: !_busy,
      child: _ios
          ? CupertinoPageScaffold(
              backgroundColor: CupertinoTheme.of(
                context,
              ).scaffoldBackgroundColor,
              navigationBar: const CupertinoNavigationBar(
                middle: Text('Correct attendance'),
              ),
              child: body,
            )
          : Scaffold(
              appBar: AppBar(title: const Text('Correct attendance')),
              body: body,
            ),
    );
  }
}
