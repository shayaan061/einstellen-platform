part of 'employee_pages.dart';

extension _LeaveOverview on _EmployeeScreenState {
  List<Widget> _leaveContent(Json data) {
    final balances = _rows(data['balances']).toList();
    final requests = _rows(data['requests']).toList();
    final canApply = _rows(data['types']).isNotEmpty && !_working;
    final labels = {
      false: Text('Requests (${requests.length})'),
      true: const Text('Holidays'),
    };
    return [
      _leaveCard(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              children: [
                const Text(
                  'Available leave',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                if (_text(data['year']) case final year?) Text(year),
              ],
            ),
            const SizedBox(height: 10),
            if (balances.isEmpty)
              const Text('No leave balances have been assigned.')
            else
              for (final balance in balances) _leaveBalance(balance),
            if (_rows(data['types']).isNotEmpty) ...[
              const SizedBox(height: 13),
              EmployeeActionButton(
                label: 'Apply for leave',
                ios: ios,
                style: EmployeeActionStyle.primary,
                icon: ios ? CupertinoIcons.plus : Icons.add,
                onPressed: canApply ? () => _newLeave(data) : null,
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (ios)
        CupertinoSlidingSegmentedControl<bool>(
          groupValue: _showHolidays,
          children: {
            for (final entry in labels.entries)
              entry.key: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: entry.value,
              ),
          },
          onValueChanged: (value) {
            if (value != null) _selectLeavePanel(value);
          },
        )
      else
        SegmentedButton<bool>(
          segments: [
            for (final entry in labels.entries)
              ButtonSegment(value: entry.key, label: entry.value),
          ],
          selected: {_showHolidays},
          showSelectedIcon: false,
          onSelectionChanged: (values) => _selectLeavePanel(values.single),
        ),
      const SizedBox(height: 8),
      if (_showHolidays) ...[
        _list(
          'Upcoming holidays',
          data['holidays'],
          _holiday,
          empty: 'No upcoming holidays.',
        ),
        if (_rows(data['optional_holidays']).isNotEmpty)
          _list('Optional holidays', data['optional_holidays'], _holiday),
      ] else ...[
        if (requests.isEmpty)
          _leaveCard(const Text('You haven’t requested any time off.'))
        else
          for (final request in requests) ...[
            _requestTile(request, data),
            const SizedBox(height: 8),
          ],
        if (data['comp_off_enabled'] == true)
          _list(
            'Compensatory time',
            data['comp_off'],
            (item) => _tile(
              _date(item['work_date']) ?? 'Compensatory time',
              subtitle: _join([_status(item['status']), item['reason']]),
            ),
          ),
      ],
    ];
  }

  Widget _leaveCard(Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: ios
          ? CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
              context,
            )
          : Theme.of(context).colorScheme.surfaceContainerLow,
      border: Border.all(
        color: ios
            ? CupertinoColors.separator
                  .resolveFrom(context)
                  .withValues(alpha: .24)
            : Theme.of(context).colorScheme.outlineVariant,
      ),
      borderRadius: BorderRadius.circular(19),
    ),
    child: Padding(padding: const EdgeInsets.all(14), child: child),
  );

  Widget _leaveBalance(Json item) {
    final available = item['available'] ?? item['remaining'] ?? item['balance'];
    final amount = num.tryParse(available?.toString() ?? '');
    final value = item['unlimited'] == true
        ? 'Unlimited'
        : amount == null
        ? '—'
        : '${NumberFormat('0.##').format(amount)} ${amount == 1 ? 'day' : 'days'}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(_leaveName(item), style: const TextStyle(fontSize: 14)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
          ),
        ],
      ),
    );
  }

  String _leaveName(Json item) =>
      _text(_map(item['leave_type'] ?? item['type'])['name'] ?? item['name']) ??
      'Time off';

  String _leaveDates(Json item) => [
    _date(item['start_date']),
    if (item['end_date'] != item['start_date']) _date(item['end_date']),
  ].whereType<String>().join(' – ');

  Widget _requestTile(Json item, Json data) {
    final content = _leaveCard(
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _leaveName(item),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(_leaveDates(item), style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 8),
                _leaveStatus(item['status']),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            ios ? CupertinoIcons.chevron_right : Icons.chevron_right,
            size: 18,
          ),
        ],
      ),
    );
    return ios
        ? CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => _showLeaveRequest(item, data),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: CupertinoColors.label.resolveFrom(context),
              ),
              child: content,
            ),
          )
        : InkWell(
            borderRadius: BorderRadius.circular(19),
            onTap: () => _showLeaveRequest(item, data),
            child: content,
          );
  }

  Widget _leaveStatus(Object? status) {
    final colors = switch (status) {
      'approved' => (const Color(0xffe6f4ce), const Color(0xff2d4b14)),
      'pending' => (const Color(0xffffedcc), const Color(0xff694408)),
      'rejected' => (const Color(0xfff9e2e5), const Color(0xff6e2636)),
      _ => (const Color(0xffe7ebf0), const Color(0xff384458)),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          _status(status) ?? 'Status unavailable',
          style: TextStyle(
            color: colors.$2,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Future<void> _showLeaveRequest(Json item, Json data) async {
    final today = _text(data['today']);
    final startDate = _text(item['start_date']);
    final statuses = {
      'pending',
      if (today != null && startDate != null && startDate.compareTo(today) > 0)
        'approved',
    };
    final cancel = _cancel(item, page.path, statuses);
    final info = Text(
      [
        _leaveDates(item),
        ?_status(item['status']),
        ?_text(item['reason']),
        ?_text(item['decision_note']),
      ].where((text) => text.isNotEmpty).join('\n'),
    );
    final action = ios
        ? await showCupertinoDialog<bool>(
            context: context,
            builder: (context) => CupertinoAlertDialog(
              title: Text(_leaveName(item)),
              content: info,
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Done'),
                ),
                if (cancel != null)
                  CupertinoDialogAction(
                    isDestructiveAction: true,
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Cancel leave'),
                  ),
              ],
            ),
          )
        : await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(_leaveName(item)),
              content: info,
              actions: [
                if (cancel != null)
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Cancel leave'),
                  ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Done'),
                ),
              ],
            ),
          );
    if (action == true && mounted) cancel?.call();
  }
}
