part of '../employee_workspace.dart';

extension _WorkspaceHome on _EmployeeWorkspaceState {
  Widget _homeHeader() {
    final status = app.attendance;
    final date = DateTime.tryParse(status?.date ?? '') ?? DateTime.now();
    final dateLabel = ios
        ? DateFormat('EEEE, d MMMM').format(date)
        : DateFormat('EEE, d MMM').format(date);
    return EiHeader(
      ios: ios,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 72),
      child: _headerContent([
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              _avatar(),
              const SizedBox(width: 12),
              Expanded(
                child: ios
                    ? const SizedBox.shrink()
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Ei.onNavyMuted,
                            ),
                          ),
                          Text(
                            _firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(width: 8),
              _companyButton(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (ios) ...[
          Text(
            dateLabel,
            style: const TextStyle(fontSize: 15, color: Color(0xc7ffffff)),
          ),
          const SizedBox(height: 2),
          Semantics(
            header: true,
            child: Text(
              '$_greeting $_firstName',
              style: const TextStyle(
                fontSize: 28,
                height: 1.2,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
          ),
        ] else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: EiPill(
              [dateLabel, ?status?.shiftName].join('  ·  '),
              background: const Color(0x14ffffff),
              foreground: Ei.onNavySoft,
            ),
          ),
        if (session.canAttend) ...[
          SizedBox(height: ios ? 16 : 20),
          ios
              ? EiGlass(ios: true, radius: 28, child: _heroCheck(ringSize: 96))
              : _heroCheck(ringSize: 136),
        ],
      ]),
    );
  }

  Widget _heroCheck({required double ringSize}) {
    final status = app.attendance;
    final current = app.needsRefresh ? null : status;
    final checkedIn = current?.checkedIn == true;
    return Row(
      children: [
        _HeroRing(attendance: current, size: ringSize),
        SizedBox(width: ios ? 14 : 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                status?.shiftName ?? 'Today',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Ei.onNavyMuted),
              ),
              const SizedBox(height: 4),
              Text(
                _statusText(status),
                style: TextStyle(
                  fontSize: ios ? 18 : 20,
                  height: 1.25,
                  fontWeight: ios ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
              SizedBox(height: ios ? 10 : 14),
              if (current == null)
                _limeButton(
                  'Refresh status',
                  app.busy ? null : app.refresh,
                  icon: ios
                      ? CupertinoIcons.arrow_clockwise
                      : Icons.refresh_rounded,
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
                ),
              if (!ios)
                EiTap(
                  ios: ios,
                  onTap: () => _select(_Tab.attendance),
                  child: const SizedBox(
                    height: 40,
                    child: Center(
                      child: Text(
                        'My attendance',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Ei.onNavySoft,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _limeButton(
    String label,
    VoidCallback? action, {
    IconData? icon,
    bool expand = true,
  }) => EiButton(
    ios: ios,
    expand: expand,
    label: label,
    onPressed: action,
    icon: icon,
    height: ios ? 44 : 48,
    fontSize: 15,
    background: Ei.lime,
    foreground: Ei.navy,
  );

  List<Widget> _homeContent() {
    final shortcuts = [
      if (EmployeePage.payslips.visible(session))
        (
          'Payslips',
          ios ? CupertinoIcons.doc_text : Icons.receipt_long_outlined,
          Ei.limeTint,
          EmployeePage.payslips,
        ),
      if (EmployeePage.directory.visible(session))
        (
          'Directory',
          ios ? CupertinoIcons.person_2 : Icons.contacts_outlined,
          Ei.blueTint,
          EmployeePage.directory,
        ),
      if (EmployeePage.org.visible(session))
        (
          'Org chart',
          ios ? CupertinoIcons.person_3 : Icons.account_tree_outlined,
          Ei.purpleTint,
          EmployeePage.org,
        ),
      if (EmployeePage.profile.visible(session))
        (
          'Documents',
          ios ? CupertinoIcons.folder : Icons.folder_outlined,
          Ei.amberTint,
          EmployeePage.profile,
        ),
    ];
    return [
      if (shortcuts.isEmpty)
        const SizedBox(height: 48)
      else
        EiCard(
          ios: ios,
          raised: true,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (label, icon, tint, page) in shortcuts)
                  Expanded(
                    child: EiShortcut(
                      ios: ios,
                      label: label,
                      icon: icon,
                      tint: tint,
                      onTap: app.busy ? null : () => _employee(page),
                    ),
                  ),
                for (var i = shortcuts.length; i < 4; i++)
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ),
        ),
      if (_home != null)
        FutureBuilder<Object?>(
          future: _home,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox.shrink();
            }
            final data = snapshot.data;
            if (data is! Json) {
              return Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _button(
                  'Refresh employee summary',
                  _refreshHome,
                  primary: false,
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _waiting(data['my_open'] as Json?),
                ..._holidays(
                  (data['holidays'] as List? ?? const [])
                      .whereType<Json>()
                      .take(3)
                      .toList(),
                ),
              ],
            );
          },
        ),
    ];
  }

  Widget _waiting(Json? pending) {
    final palette = _palette;
    final leave = EmployeePage.leave.visible(session)
        ? _count(pending?['leave'])
        : null;
    final corrections = EmployeePage.corrections.visible(session)
        ? _count(pending?['corrections'])
        : null;
    final total = (leave ?? 0) + (corrections ?? 0);
    final chips = [
      if (leave != null) ('Leave requests', leave, () => _select(_Tab.leave)),
      if (corrections != null)
        ('Corrections', corrections, () => _employee(EmployeePage.corrections)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ios) EiSectionTitle('Waiting for you', ios: ios),
        if (!ios) const SizedBox(height: 16),
        EiCard(
          ios: ios,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: total == 0 ? Ei.limeTint.$1 : Ei.amberTint.$1,
                    ),
                    child: Icon(
                      total == 0
                          ? (ios
                                ? CupertinoIcons.checkmark_alt
                                : Icons.check_rounded)
                          : (ios ? CupertinoIcons.clock : Icons.schedule),
                      size: 20,
                      color: total == 0 ? Ei.limeTint.$2 : Ei.amberTint.$2,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          total == 0
                              ? "You're all caught up"
                              : total == 1
                              ? '1 request in progress'
                              : '$total requests in progress',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          total == 0
                              ? 'Nothing waiting for you right now'
                              : 'Waiting for approval',
                          style: TextStyle(fontSize: 13, color: palette.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (chips.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, count, action) in chips)
                      EiTap(
                        ios: ios,
                        radius: 18,
                        onTap: app.busy ? null : action,
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: palette.chip,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: palette.text,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: palette.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _holidays(List<Json> holidays) {
    if (holidays.isEmpty) return const [];
    final palette = _palette;
    if (ios) {
      return [
        EiSectionTitle('Upcoming holidays', ios: ios),
        EiGroup(
          ios: ios,
          children: [
            for (final holiday in holidays)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: CupertinoColors.systemGreen,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        CupertinoIcons.sun_max,
                        size: 18,
                        color: CupertinoColors.white,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        holiday['name']?.toString() ?? 'Holiday',
                        style: TextStyle(fontSize: 16, color: palette.text),
                      ),
                    ),
                    Text(
                      _formatDate(holiday['date']?.toString()) ?? '',
                      style: TextStyle(fontSize: 15, color: palette.muted),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ];
    }
    return [
      EiSectionTitle('Upcoming holidays', ios: ios),
      SizedBox(
        height: 128,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: holidays.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final holiday = holidays[index];
            return SizedBox(
              width: 160,
              child: EiCard(
                ios: ios,
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Ei.greenTint.$1,
                      ),
                      child: Icon(
                        Icons.wb_sunny_outlined,
                        size: 18,
                        color: Ei.greenTint.$2,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      holiday['name']?.toString() ?? 'Holiday',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(holiday['date']?.toString()) ?? '',
                      style: TextStyle(fontSize: 12, color: palette.muted),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ];
  }
}
