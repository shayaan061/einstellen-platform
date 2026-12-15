import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';

import 'attendance_calendar.dart';
import 'attendance_controller.dart';
import 'employee_action_button.dart';
import 'employee_pages.dart';
import 'platform_api.dart';

const workspaceNavy = Color(0xff0a152f);
const workspaceLime = Color(0xffc7f84c);
const _glassBarHeight = 56.0;
const _glassBarGap = 7.0;
const workspaceBackground = Color(0xfff4f6f1);

enum _Tab {
  home('Home', CupertinoIcons.house, Icons.home_outlined),
  attendance('Attendance', CupertinoIcons.clock, Icons.schedule),
  leave('Time off', CupertinoIcons.calendar, Icons.event_outlined),
  me('Me', CupertinoIcons.person_crop_circle, Icons.account_circle_outlined);

  const _Tab(this.label, this.cupertinoIcon, this.materialIcon);
  final String label;
  final IconData cupertinoIcon;
  final IconData materialIcon;
}

class EmployeeWorkspace extends StatefulWidget {
  const EmployeeWorkspace({
    super.key,
    required this.controller,
    required this.session,
    required this.ios,
    required this.themeMode,
    required this.onThemeChanged,
  });

  final AttendanceController controller;
  final PlatformSession session;
  final bool ios;
  final ThemeMode themeMode;
  final Future<bool> Function(ThemeMode) onThemeChanged;

  @override
  State<EmployeeWorkspace> createState() => _EmployeeWorkspaceState();
}

class _EmployeeWorkspaceState extends State<EmployeeWorkspace> {
  _Tab _tab = _Tab.home;
  Future<Object?>? _home;

  AttendanceController get app => widget.controller;
  PlatformSession get session => widget.session;
  bool get ios => widget.ios;

  @override
  void initState() {
    super.initState();
    _loadHome();
  }

  void _loadHome() {
    if (EmployeePage.home.visible(session)) {
      _home = app.api.employee(EmployeePage.home.path);
    }
  }

  void _select(_Tab tab) {
    if (_tab == tab) return;
    setState(() {
      _tab = tab;
      if (tab == _Tab.home) _loadHome();
    });
  }

  Future<void> _navigate(WidgetBuilder screen) =>
      Navigator.of(context).push<void>(
        ios
            ? CupertinoPageRoute(builder: screen)
            : MaterialPageRoute(builder: screen),
      );

  void _employee(EmployeePage page) {
    if (!app.busy && page.visible(session)) {
      unawaited(
        _navigate(
          (_) => EmployeePageView(
            page: page,
            api: app.api,
            ios: ios,
            companyName: session.active!.name,
            onSessionExpired: () => unawaited(app.sessionExpired()),
          ),
        ),
      );
    }
  }

  void _calendar() {
    if (app.busy) return;
    unawaited(
      _navigate(
        (_) => AttendanceCalendar(
          api: app.api,
          companyName: session.active!.name,
          initialDate:
              DateTime.tryParse(app.attendance?.date ?? '') ?? DateTime.now(),
          ios: ios,
          onSessionExpired: () => unawaited(app.sessionExpired()),
        ),
      ),
    );
  }

  Color get _canvas => ios
      ? CupertinoTheme.of(context).scaffoldBackgroundColor
      : Theme.of(context).colorScheme.surface;

  Color get _primaryText => ios
      ? CupertinoColors.label.resolveFrom(context)
      : Theme.of(context).colorScheme.onSurface;

  Color get _surface => ios
      ? CupertinoDynamicColor.resolve(
          const CupertinoDynamicColor.withBrightness(
            color: CupertinoColors.white,
            darkColor: Color(0xff19212b),
          ),
          context,
        )
      : Theme.of(context).colorScheme.surfaceContainerLow;

  Color get _line => ios
      ? CupertinoColors.separator.resolveFrom(context).withValues(alpha: .28)
      : Theme.of(context).colorScheme.outlineVariant;

  Color get _muted => ios
      ? CupertinoColors.secondaryLabel.resolveFrom(context)
      : Theme.of(context).colorScheme.onSurfaceVariant;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _Tab.home,
      if (session.canAttend) _Tab.attendance,
      if (EmployeePage.leave.visible(session)) _Tab.leave,
      _Tab.me,
    ];
    final selected = tabs.contains(_tab) ? _tab : _Tab.home;
    final index = tabs.indexOf(selected);
    final safeBottom = ios ? MediaQuery.viewPaddingOf(context).bottom : 0.0;
    final bottomInset = ios ? safeBottom + _glassBarHeight + _glassBarGap : 0.0;
    final page = Column(
      children: [
        _workspaceBar(),
        Expanded(
          child: selected == _Tab.leave
              ? EmployeePageView(
                  page: EmployeePage.leave,
                  embedded: true,
                  bottomInset: bottomInset,
                  api: app.api,
                  ios: ios,
                  companyName: session.active!.name,
                  onSessionExpired: () => unawaited(app.sessionExpired()),
                )
              : _scroll(selected, bottomInset: bottomInset),
        ),
      ],
    );
    if (ios) {
      return CupertinoPageScaffold(
        backgroundColor: _canvas,
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Positioned.fill(child: page),
              Positioned(
                left: 14,
                right: 14,
                bottom: safeBottom + _glassBarGap,
                child: _glassTabBar(tabs, index),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: _canvas,
      body: SafeArea(bottom: false, child: page),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => _select(tabs[value]),
        destinations: [
          for (final tab in tabs)
            NavigationDestination(
              icon: Icon(tab.materialIcon),
              label: tab.label,
            ),
        ],
      ),
    );
  }

  Widget _glassTabBar(List<_Tab> tabs, int index) {
    const radius = BorderRadius.all(Radius.circular(29));
    final glass = MediaQuery.highContrastOf(context)
        ? _surface
        : CupertinoDynamicColor.resolve(
            const CupertinoDynamicColor.withBrightness(
              color: Color(0xe8ffffff),
              darkColor: Color(0xe1252e3a),
            ),
            context,
          );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 450),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: Color(0x36111a2e),
                blurRadius: 21,
                offset: Offset(0, 7),
              ),
            ],
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: _line),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: MediaQuery.removeViewPadding(
                context: context,
                removeBottom: true,
                child: CupertinoTabBar(
                  height: _glassBarHeight,
                  border: const Border(),
                  currentIndex: index,
                  onTap: (value) => _select(tabs[value]),
                  backgroundColor: glass,
                  inactiveColor: _muted,
                  items: [
                    for (final tab in tabs)
                      BottomNavigationBarItem(
                        icon: Icon(tab.cupertinoIcon),
                        activeIcon: DecoratedBox(
                          decoration: BoxDecoration(
                            color: workspaceLime.withValues(alpha: .18),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            child: Icon(tab.cupertinoIcon),
                          ),
                        ),
                        label: tab.label,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _workspaceBar() {
    final canSwitch = session.companies.length > 1 && !app.busy;
    return _companyHeader(canSwitch);
  }

  String get _initials => session.account.name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part.characters.first)
      .join()
      .toUpperCase();

  Widget _companyHeader(bool canSwitch) {
    return Align(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 596),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 5),
          child: Row(
            children: [
              Flexible(
                child: _tap(
                  label: canSwitch ? 'Change company' : null,
                  action: canSwitch ? app.showCompanies : null,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _line),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/brand/mark.png',
                            width: 25,
                            height: 18,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              session.active!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (canSwitch) ...[
                            const SizedBox(width: 6),
                            Icon(
                              ios
                                  ? CupertinoIcons.chevron_down
                                  : Icons.expand_more,
                              size: 14,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              _tap(
                label: 'My account',
                action: () => _select(_Tab.me),
                child: Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: workspaceLime,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    _initials.isEmpty ? 'Me' : _initials,
                    style: const TextStyle(
                      color: workspaceNavy,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scroll(_Tab tab, {required double bottomInset}) =>
      SingleChildScrollView(
        key: ValueKey(tab),
        padding: EdgeInsets.fromLTRB(18, 8, 18, 14 + bottomInset),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (app.message case final message?) ...[
                  _card(Semantics(liveRegion: true, child: Text(message))),
                  if (app.showLocationSettings)
                    _button(
                      'Open Settings',
                      Geolocator.openAppSettings,
                      primary: false,
                    ),
                  const SizedBox(height: 12),
                ],
                ...switch (tab) {
                  _Tab.home => _homeContent(),
                  _Tab.attendance => _attendanceContent(),
                  _Tab.me => _meContent(),
                  _Tab.leave => const <Widget>[],
                },
              ],
            ),
          ),
        ),
      );

  List<Widget> _homeContent() {
    final status = app.attendance;
    return [
      _heading('Home', _dateLabel(status)),
      _identity(),
      if (session.canAttend) ...[
        const SizedBox(height: 15),
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Today’s attendance',
                style: const TextStyle(
                  color: CupertinoColors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                _statusText(status),
                style: const TextStyle(color: Color(0xffd9e7dc)),
              ),
              if (status?.shiftName case final shift?)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    shift,
                    style: const TextStyle(color: Color(0xffd9e7dc)),
                  ),
                ),
              const SizedBox(height: 12),
              _button('Open attendance', () => _select(_Tab.attendance)),
            ],
          ),
          dark: true,
        ),
      ],
      const SizedBox(height: 18),
      _label('Quick actions'),
      const SizedBox(height: 8),
      _shortcutGrid([
        if (session.canAttend)
          _shortcut(
            'Attendance calendar',
            ios ? CupertinoIcons.calendar : Icons.calendar_month_outlined,
            _calendar,
          ),
        if (EmployeePage.leave.visible(session))
          _shortcut(
            'Time off',
            ios ? CupertinoIcons.calendar : Icons.event_outlined,
            () => _select(_Tab.leave),
          ),
        if (EmployeePage.payslips.visible(session))
          _shortcut(
            'Payslips',
            EmployeePage.payslips.iosIconOrAndroid(ios),
            () => _employee(EmployeePage.payslips),
          ),
        if (EmployeePage.requests.visible(session))
          _shortcut(
            'My requests',
            EmployeePage.requests.iosIconOrAndroid(ios),
            () => _employee(EmployeePage.requests),
          ),
        _shortcut(
          'Employee tools',
          ios ? CupertinoIcons.square_grid_2x2 : Icons.grid_view,
          () => _select(_Tab.me),
        ),
      ]),
      if (_home != null)
        FutureBuilder<Object?>(
          future: _home,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox.shrink();
            }
            final data = snapshot.data;
            if (data is! Json) {
              return _button(
                'Refresh employee summary',
                () => setState(_loadHome),
                primary: false,
              );
            }
            final pending = data['my_open'] as Json?;
            final holidays = (data['holidays'] as List? ?? const [])
                .whereType<Json>()
                .take(2)
                .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (pending != null && pending.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _label('Pending requests'),
                  const SizedBox(height: 7),
                  _card(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (pending['leave'] case final int count
                            when EmployeePage.leave.visible(session))
                          _summaryRow(
                            'Time off',
                            '$count',
                            () => _select(_Tab.leave),
                          ),
                        if (pending['corrections'] case final int count
                            when EmployeePage.corrections.visible(session))
                          _summaryRow(
                            'Attendance corrections',
                            '$count',
                            () => _employee(EmployeePage.corrections),
                          ),
                      ],
                    ),
                  ),
                ],
                if (holidays.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _label('Upcoming holidays'),
                  const SizedBox(height: 7),
                  _card(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final holiday in holidays)
                          _summaryRow(
                            holiday['name']?.toString() ?? 'Holiday',
                            _formatDate(holiday['date']?.toString()) ?? '',
                            null,
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
    ];
  }

  List<Widget> _attendanceContent() {
    final status = app.attendance;
    final current = app.needsRefresh ? null : status;
    final activity = status?.activity ?? const [];
    final recent = activity.reversed.take(4).toList();
    return [
      _heading(
        'Attendance',
        [_dateLabel(status), ?status?.shiftName].join(' · '),
      ),
      _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _label('Time at work'),
                _statusChip(
                  _statusText(status),
                  active: current?.checkedIn == true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _WorkRing(attendance: current, ios: ios, muted: _muted),
            const SizedBox(height: 12),
            if (current == null)
              _button('Refresh status', app.busy ? null : app.refresh)
            else ...[
              _button(
                current.checkedIn ? 'Check out' : 'Check in',
                app.busy || !current.canPunch ? null : app.punch,
              ),
              if (!current.canPunch)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    current.enabled
                        ? 'This attendance period is locked.'
                        : 'Your company records attendance on its own devices.',
                    style: TextStyle(color: _muted),
                  ),
                ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _label('Activity'),
          _button('Attendance calendar', _calendar, primary: false),
        ],
      ),
      if (recent.isNotEmpty)
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final punch in recent)
                _summaryRow(
                  punch.checkedOut ? 'Checkout' : 'Check-in',
                  _formatTime(punch.at),
                  null,
                ),
            ],
          ),
        )
      else if (status != null &&
          (status.checkInTime != null || status.checkOutTime != null))
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Last recorded shift · ${_formatDate(status.recordedDate)}',
                style: TextStyle(color: _muted),
              ),
              if (status.checkInTime case final time?)
                _summaryRow('First check-in', _formatTime(time), null),
              if (status.checkOutTime case final time?)
                _summaryRow('Latest checkout', _formatTime(time), null),
            ],
          ),
        )
      else
        _card(
          Text(
            'No punches recorded for this shift.',
            style: TextStyle(color: _muted),
          ),
        ),
      if (EmployeePage.corrections.visible(session)) ...[
        const SizedBox(height: 10),
        _card(
          _summaryRow(
            'Attendance corrections',
            '›',
            () => _employee(EmployeePage.corrections),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
        ),
      ],
      if (current != null)
        _button(
          'Refresh status',
          app.busy ? null : app.refresh,
          primary: false,
        ),
    ];
  }

  List<Widget> _meContent() => [
    _heading('Me', 'Your account and employee tools'),
    _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: workspaceLime,
                ),
                child: Text(
                  _initials.isEmpty ? 'Me' : _initials,
                  style: const TextStyle(
                    color: workspaceNavy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: _identity()),
            ],
          ),
          if (EmployeePage.profile.visible(session)) ...[
            const SizedBox(height: 8),
            _button(
              'View profile',
              () => _employee(EmployeePage.profile),
              primary: false,
            ),
          ],
        ],
      ),
    ),
    const SizedBox(height: 8),
    _card(
      _summaryRow('Theme', '${_themeLabel(widget.themeMode)}  ›', _chooseTheme),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
    ),
    const SizedBox(height: 4),
    EmployeeMenu(
      session: session,
      api: app.api,
      ios: ios,
      onSessionExpired: () => unawaited(app.sessionExpired()),
    ),
    EmployeeActionButton(
      label: 'Log out',
      ios: ios,
      onPressed: app.busy ? null : app.logout,
      style: EmployeeActionStyle.destructive,
      icon: ios ? CupertinoIcons.square_arrow_right : Icons.logout,
    ),
  ];

  String _themeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
    ThemeMode.system => 'System',
  };

  Future<void> _chooseTheme() async {
    final mode = ios
        ? await showCupertinoModalPopup<ThemeMode>(
            context: context,
            builder: (context) => CupertinoActionSheet(
              title: const Text('Theme'),
              actions: [
                for (final mode in ThemeMode.values)
                  CupertinoActionSheetAction(
                    isDefaultAction: mode == widget.themeMode,
                    onPressed: () => Navigator.pop(context, mode),
                    child: Text(_themeLabel(mode)),
                  ),
              ],
              cancelButton: CupertinoActionSheetAction(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ),
          )
        : await showDialog<ThemeMode>(
            context: context,
            builder: (context) => SimpleDialog(
              title: const Text('Theme'),
              children: [
                for (final mode in ThemeMode.values)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, mode),
                    child: Row(
                      children: [
                        Expanded(child: Text(_themeLabel(mode))),
                        if (mode == widget.themeMode) const Icon(Icons.check),
                      ],
                    ),
                  ),
              ],
            ),
          );
    if (mode == null || !mounted) return;
    final saved = await widget.onThemeChanged(mode);
    if (saved || !mounted) return;
    const message = 'The theme changed, but this device could not save it.';
    if (ios) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('Theme'),
          content: const Text(message),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(message)));
    }
  }

  String _dateLabel(Attendance? status) =>
      _formatDate(status?.date) ??
      DateFormat.MMMMEEEEd().format(DateTime.now());

  String? _formatDate(String? value) {
    final parsed = DateTime.tryParse(value ?? '');
    return parsed == null ? null : DateFormat.yMMMMd().format(parsed);
  }

  String _formatTime(String value) {
    final parsed = DateTime.tryParse('2000-01-01T$value');
    return parsed == null ? value : DateFormat.jm().format(parsed);
  }

  String _statusText(Attendance? status) => status == null || app.needsRefresh
      ? 'Status unavailable'
      : status.checkedIn
      ? 'Checked in'
      : status.checkOutTime == null
      ? 'Not checked in'
      : 'Checked out';

  Widget _heading(String title, String subtitle) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 37,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.6,
          ),
        ),
        const SizedBox(height: 2),
        Text(subtitle, style: TextStyle(color: _muted, fontSize: 14)),
      ],
    ),
  );

  Widget _identity() {
    final account = session.account;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (account.name.isNotEmpty) _label(account.name),
        if (account.email.isNotEmpty)
          Text(account.email, style: TextStyle(color: _muted, fontSize: 14)),
      ],
    );
  }

  Widget _label(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      letterSpacing: -.3,
    ),
  );

  Widget _card(
    Widget child, {
    bool dark = false,
    EdgeInsetsGeometry padding = const EdgeInsets.all(15),
  }) => Container(
    decoration: BoxDecoration(
      color: dark ? workspaceNavy : _surface,
      border: Border.all(color: dark ? workspaceNavy : _line),
      borderRadius: BorderRadius.circular(22),
    ),
    padding: padding,
    child: child,
  );

  Widget _statusChip(String label, {required bool active}) => DecoratedBox(
    decoration: BoxDecoration(
      color: active ? workspaceLime : _canvas,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: active ? workspaceNavy : _muted,
        ),
      ),
    ),
  );

  Widget _shortcutGrid(List<Widget> actions) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var index = 0; index < actions.length; index += 2) ...[
        if (index > 0) const SizedBox(height: 9),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: actions[index]),
              const SizedBox(width: 9),
              Expanded(
                child: index + 1 < actions.length
                    ? actions[index + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ],
    ],
  );

  Widget _shortcut(String label, IconData icon, VoidCallback action) => _tap(
    action: app.busy ? null : action,
    child: SizedBox(
      width: double.infinity,
      child: _card(
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: _primaryText),
              const SizedBox(height: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _primaryText,
                ),
              ),
            ],
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      ),
    ),
  );

  Widget _summaryRow(String label, String value, VoidCallback? action) => _tap(
    action: action,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: _muted),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _tap({
    String? label,
    required VoidCallback? action,
    required Widget child,
  }) {
    if (action == null) return child;
    return Semantics(
      label: label,
      button: true,
      child: ios
          ? CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: action,
              child: child,
            )
          : InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: action,
              child: child,
            ),
    );
  }

  Widget _button(String label, VoidCallback? action, {bool primary = true}) =>
      EmployeeActionButton(
        label: label,
        onPressed: action,
        ios: ios,
        style: primary
            ? EmployeeActionStyle.primary
            : EmployeeActionStyle.secondary,
      );
}

extension on EmployeePage {
  IconData iosIconOrAndroid(bool ios) => ios ? iosIcon : androidIcon;
}

class _WorkRing extends StatefulWidget {
  const _WorkRing({
    required this.attendance,
    required this.ios,
    required this.muted,
  });

  final Attendance? attendance;
  final bool ios;
  final Color muted;

  @override
  State<_WorkRing> createState() => _WorkRingState();
}

class _WorkRingState extends State<_WorkRing> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _WorkRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attendance != widget.attendance) _syncTicker();
  }

  void _syncTicker() {
    _ticker?.cancel();
    final attendance = widget.attendance;
    if (attendance?.checkedIn == true && attendance?.workedMinutes != null) {
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _clock(Duration span) => [
    span.inHours,
    span.inMinutes % 60,
    span.inSeconds % 60,
  ].map((amount) => amount.toString().padLeft(2, '0')).join(':');

  String _scheduled(int minutes) => [
    if (minutes >= 60) '${minutes ~/ 60}h',
    if (minutes % 60 != 0) '${minutes % 60}m',
  ].join(' ');

  @override
  Widget build(BuildContext context) {
    final attendance = widget.attendance;
    final worked = attendance?.workDuration;
    final schedule = attendance?.scheduledMinutes ?? 0;
    final remaining = schedule * 60 - (worked?.inSeconds ?? 0);
    final progress = schedule > 0 && worked != null
        ? (worked.inSeconds / (schedule * 60)).clamp(0.0, 1.0)
        : 0.0;
    final track = widget.ios
        ? CupertinoColors.systemGrey5.resolveFrom(context)
        : Theme.of(context).colorScheme.surfaceContainerHighest;
    final accent = widget.ios
        ? CupertinoDynamicColor.resolve(
            CupertinoTheme.of(context).primaryColor,
            context,
          )
        : Theme.of(context).colorScheme.primary;
    final label = worked == null ? 'Time unavailable' : _clock(worked);
    final denominator = schedule > 0
        ? 'of ${_scheduled(schedule)} scheduled'
        : 'Shift length unavailable';
    return Column(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: AspectRatio(
              aspectRatio: 1,
              child: Semantics(
                label: 'Time at work, $label, $denominator',
                excludeSemantics: true,
                child: CustomPaint(
                  painter: _RingPainter(
                    progress: progress,
                    track: track,
                    foreground: accent,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(23),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            worked == null ? '—' : label,
                            style: const TextStyle(
                              fontSize: 34,
                              fontFeatures: [FontFeature.tabularFigures()],
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                          ),
                        ),
                        Text(
                          denominator,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: widget.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (schedule > 0 && worked != null) ...[
          const SizedBox(height: 9),
          Text(
            remaining > 0
                ? '${_scheduled((remaining / 60).ceil())} remaining'
                : 'Scheduled time reached',
            style: TextStyle(color: widget.muted, fontSize: 13),
          ),
        ],
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.track,
    required this.foreground,
  });

  final double progress;
  final Color track;
  final Color foreground;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 13.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - width) / 2;
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, border..color = track);
    if (progress == 0) return;
    const start = -math.pi / 2;
    final sweep = math.pi * 2 * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start,
      sweep,
      false,
      border..color = foreground,
    );
    final tip =
        center +
        Offset(math.cos(start + sweep), math.sin(start + sweep)) * radius;
    canvas.drawCircle(tip, width / 2, Paint()..color = workspaceLime);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.track != track ||
      oldDelegate.foreground != foreground;
}
