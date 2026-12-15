part of '../employee_workspace.dart';

extension _WorkspaceAttendance on _EmployeeWorkspaceState {
  Widget _attendanceHeader() {
    final status = app.attendance;
    final current = app.needsRefresh ? null : status;
    final checkedIn = current?.checkedIn == true;
    return EiHeader(
      ios: ios,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 72),
      child: _headerContent([
        SizedBox(
          height: 44,
          child: Row(
            children: [
              _avatar(),
              const Spacer(),
              if (status?.shiftName case final shift?)
                Flexible(
                  child: EiPill(
                    shift,
                    height: 36,
                    fontSize: 13,
                    icon: ios ? CupertinoIcons.clock : Icons.schedule,
                    background: const Color(0x14ffffff),
                    foreground: Ei.onNavySoft,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        EiGlass(
          ios: ios,
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _dateLabel(status),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Ei.onNavyMuted,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      _statusText(status),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (current == null)
                _limeButton(
                  'Refresh',
                  app.busy ? null : app.refresh,
                  expand: false,
                )
              else
                _limeButton(
                  checkedIn ? 'Check out' : 'Check in',
                  app.busy || !current.canPunch ? null : app.punch,
                  icon: checkedIn
                      ? (ios
                            ? CupertinoIcons.arrow_left_to_line
                            : Icons.logout_rounded)
                      : (ios
                            ? CupertinoIcons.arrow_right_to_line
                            : Icons.login_rounded),
                  expand: false,
                ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const Text(
          'ME',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: .9,
            color: Ei.lime,
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: Text(
            'Attendance',
            style: TextStyle(
              fontSize: ios ? 30 : 28,
              height: 1.2,
              fontWeight: ios ? FontWeight.w700 : FontWeight.w600,
              letterSpacing: -.5,
            ),
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Open your calendar to see a day or ask for a correction.',
          style: TextStyle(fontSize: 13, height: 1.38, color: Ei.onNavyMuted),
        ),
      ]),
    );
  }

  List<Widget> _attendanceContent() {
    final palette = _palette;
    final status = app.attendance;
    final current = app.needsRefresh ? null : status;
    final activity = status?.activity ?? const [];
    final recent = activity.reversed.take(4).toList();
    return [
      EiCard(
        ios: ios,
        raised: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Time at work',
                  style: TextStyle(fontSize: 13, color: palette.muted),
                ),
                _statusChip(
                  _statusText(status),
                  active: current?.checkedIn == true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _WorkRing(attendance: current, ios: ios, muted: palette.muted),
            if (current != null && !current.canPunch)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  current.enabled
                      ? 'This attendance period is locked.'
                      : 'Your company records attendance on its own devices.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.muted),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      EiGroup(
        ios: ios,
        children: [
          _row(
            'Attendance calendar',
            subtitle: 'See each day or ask for a correction',
            icon: ios ? CupertinoIcons.calendar : Icons.calendar_month_outlined,
            tint: Ei.blueTint,
            action: _calendar,
          ),
          if (EmployeePage.corrections.visible(session))
            _row(
              'Attendance corrections',
              subtitle: 'Your requests and their status',
              icon: ios ? CupertinoIcons.clock : Icons.schedule,
              tint: Ei.amberTint,
              action: () => _employee(EmployeePage.corrections),
            ),
        ],
      ),
      EiSectionTitle('Activity', ios: ios),
      EiCard(
        ios: ios,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (recent.isNotEmpty)
              for (final punch in recent)
                _summaryRow(
                  punch.checkedOut ? 'Checkout' : 'Check-in',
                  _formatTime(punch.at),
                )
            else if (status != null &&
                (status.checkInTime != null ||
                    status.checkOutTime != null)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Last recorded shift · ${_formatDate(status.recordedDate)}',
                  style: TextStyle(color: palette.muted, fontSize: 13),
                ),
              ),
              if (status.checkInTime case final time?)
                _summaryRow('First check-in', _formatTime(time)),
              if (status.checkOutTime case final time?)
                _summaryRow('Latest checkout', _formatTime(time)),
            ] else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'No punches recorded for this shift.',
                  style: TextStyle(color: palette.muted),
                ),
              ),
          ],
        ),
      ),
      if (current != null) ...[
        const SizedBox(height: 12),
        _button(
          'Refresh status',
          app.busy ? null : app.refresh,
          primary: false,
        ),
      ],
    ];
  }
}
