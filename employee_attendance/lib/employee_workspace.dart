import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';

import 'attendance_calendar.dart';
import 'attendance_controller.dart';
import 'ei_design.dart';
import 'employee_action_button.dart';
import 'employee_pages.dart';
import 'platform_api.dart';

const workspaceNavy = Ei.navy;
const workspaceLime = Ei.lime;

enum _Tab {
  home(
    'Home',
    CupertinoIcons.house,
    CupertinoIcons.house_fill,
    Icons.home_outlined,
    Icons.home_rounded,
  ),
  leave(
    'Time off',
    CupertinoIcons.calendar,
    CupertinoIcons.calendar,
    Icons.event_outlined,
    Icons.event_rounded,
  ),
  attendance(
    'Attendance',
    CupertinoIcons.arrow_right_to_line,
    CupertinoIcons.arrow_right_to_line,
    Icons.login_rounded,
    Icons.login_rounded,
  ),
  approvals(
    'Approvals',
    CupertinoIcons.checkmark_seal,
    CupertinoIcons.checkmark_seal_fill,
    Icons.done_all_rounded,
    Icons.done_all_rounded,
  ),
  me(
    'Me',
    CupertinoIcons.person,
    CupertinoIcons.person_fill,
    Icons.person_outline_rounded,
    Icons.person_rounded,
  );

  const _Tab(
    this.label,
    this.cupertinoIcon,
    this.cupertinoActive,
    this.materialIcon,
    this.materialActive,
  );
  final String label;
  final IconData cupertinoIcon;
  final IconData cupertinoActive;
  final IconData materialIcon;
  final IconData materialActive;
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
  EiPalette get _palette => EiPalette.of(context, ios: ios);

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

  bool get _canSwitch => session.companies.length > 1 && !app.busy;

  String get _initials {
    final initials = eiInitials(session.account.name);
    return initials.isEmpty ? 'Me' : initials;
  }

  String get _firstName {
    final name = session.account.name.trim();
    return name.isEmpty ? 'there' : name.split(RegExp(r'\s+')).first;
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    return hour < 12
        ? 'Good morning,'
        : hour < 17
        ? 'Good afternoon,'
        : 'Good evening,';
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _Tab.home,
      if (EmployeePage.leave.visible(session)) _Tab.leave,
      if (session.canAttend) _Tab.attendance,
      if (EmployeePage.approvals.visible(session)) _Tab.approvals,
      _Tab.me,
    ];
    final selected = tabs.contains(_tab) ? _tab : _Tab.home;
    final palette = _palette;
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    final navBottom = ios ? math.max(safeBottom - 6, 12.0) : 16 + safeBottom;
    final bottomInset = navBottom + EiBottomNav.height + 16;
    Widget embedded(EmployeePage page) => EmployeePageView(
      key: ValueKey(page),
      page: page,
      embedded: true,
      bottomInset: bottomInset,
      api: app.api,
      ios: ios,
      companyName: session.active!.name,
      onSessionExpired: () => unawaited(app.sessionExpired()),
    );
    final page = switch (selected) {
      _Tab.leave => embedded(EmployeePage.leave),
      _Tab.approvals => embedded(EmployeePage.approvals),
      _ => _scroll(selected, bottomInset: bottomInset),
    };
    final nav = EiBottomNav(
      ios: ios,
      index: tabs.indexOf(selected),
      onSelect: (value) => _select(tabs[value]),
      items: [
        for (final tab in tabs)
          EiNavItem(
            label: tab.label,
            icon: ios ? tab.cupertinoIcon : tab.materialIcon,
            activeIcon: ios ? tab.cupertinoActive : tab.materialActive,
            center: tab == _Tab.attendance,
          ),
      ],
    );
    final body = Stack(
      children: [
        Positioned.fill(child: page),
        Positioned(left: 16, right: 16, bottom: navBottom, child: nav),
      ],
    );
    if (ios) {
      return CupertinoPageScaffold(
        backgroundColor: palette.canvas,
        child: body,
      );
    }
    return Scaffold(backgroundColor: palette.canvas, body: body);
  }

  Widget _scroll(_Tab tab, {required double bottomInset}) {
    final (header, content) = switch (tab) {
      _Tab.home => (_homeHeader(), _homeContent()),
      _Tab.attendance => (_attendanceHeader(), _attendanceContent()),
      _ => (_meHeader(), _meContent()),
    };
    return SingleChildScrollView(
      key: ValueKey(tab),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Transform.translate(
            offset: Offset(0, tab == _Tab.me ? 0 : -48),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    tab == _Tab.me ? 16 : 0,
                    16,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...content,
                      if (app.message case final message?) ...[
                        const SizedBox(height: 12),
                        _notice(message),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notice(String message) => EiCard(
    ios: ios,
    color: _palette.dark ? const Color(0xff3a2a12) : const Color(0xffffe8bf),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: TextStyle(
              color: _palette.dark
                  ? const Color(0xffffe8bf)
                  : const Color(0xff4a2e00),
              height: 1.4,
            ),
          ),
        ),
        if (app.showLocationSettings) ...[
          const SizedBox(height: 10),
          _button('Open Settings', Geolocator.openAppSettings, primary: false),
        ],
      ],
    ),
  );

  Widget _headerContent(List<Widget> children) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _avatar({double size = 44}) => EiTap(
    ios: ios,
    label: 'My account',
    radius: size / 2,
    onTap: () => _select(_Tab.me),
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ios ? const Color(0x21ffffff) : Ei.lime,
        shape: BoxShape.circle,
        border: ios ? Border.all(color: const Color(0x3dffffff)) : null,
      ),
      child: Text(
        _initials,
        style: TextStyle(
          color: ios ? Ei.onNavy : Ei.navy,
          fontSize: size * .34,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );

  Widget _companyButton() => EiTap(
    ios: ios,
    label: _canSwitch ? 'Change company' : null,
    radius: 22,
    onTap: _canSwitch ? app.showCompanies : null,
    child: Container(
      height: 44,
      constraints: const BoxConstraints(maxWidth: 170),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: ios ? const Color(0x21ffffff) : const Color(0x14ffffff),
        borderRadius: BorderRadius.circular(999),
        border: ios ? Border.all(color: const Color(0x3dffffff)) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              session.active!.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Ei.onNavy,
              ),
            ),
          ),
          if (_canSwitch) ...[
            const SizedBox(width: 6),
            Icon(
              ios ? CupertinoIcons.chevron_down : Icons.expand_more,
              size: 14,
              color: Ei.onNavySoft,
            ),
          ],
        ],
      ),
    ),
  );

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
                  () => setState(_loadHome),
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

  Widget _meHeader() {
    final account = session.account;
    return EiHeader(
      ios: ios,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
      child: _headerContent([
        Row(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Ei.lime,
                shape: BoxShape.circle,
              ),
              child: Text(
                _initials,
                style: const TextStyle(
                  color: Ei.navy,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (account.name.isNotEmpty)
                    Text(
                      account.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (account.email.isNotEmpty)
                    Text(
                      account.email,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Ei.onNavyMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Text(
          session.active!.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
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
            'Me',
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
          'Your account and employee tools',
          style: TextStyle(fontSize: 13, color: Ei.onNavyMuted),
        ),
      ]),
    );
  }

  List<Widget> _meContent() => [
    EiGroup(
      ios: ios,
      children: [
        if (EmployeePage.profile.visible(session))
          _row(
            'View profile',
            subtitle: 'Personal details and documents',
            icon: ios ? CupertinoIcons.person : Icons.person_outline_rounded,
            tint: Ei.limeTint,
            action: () => _employee(EmployeePage.profile),
          ),
        if (_canSwitch)
          _row(
            'Change company',
            subtitle: session.active!.name,
            icon: ios ? CupertinoIcons.building_2_fill : Icons.business_rounded,
            tint: Ei.purpleTint,
            action: app.showCompanies,
          ),
        _row(
          'Theme',
          value: _themeLabel(widget.themeMode),
          icon: ios ? CupertinoIcons.circle_lefthalf_fill : Icons.contrast,
          tint: Ei.blueTint,
          action: _chooseTheme,
        ),
      ],
    ),
    EmployeeMenu(
      session: session,
      api: app.api,
      ios: ios,
      onSessionExpired: () => unawaited(app.sessionExpired()),
    ),
    const SizedBox(height: 18),
    EmployeeActionButton(
      label: 'Log out',
      ios: ios,
      onPressed: app.busy ? null : app.logout,
      style: EmployeeActionStyle.destructive,
      icon: ios ? CupertinoIcons.square_arrow_right : Icons.logout,
    ),
    const SizedBox(height: 18),
    Center(
      child: Text(
        'Powered by Einstellen.AI',
        style: TextStyle(fontSize: 12, color: _palette.muted),
      ),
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

  Widget _row(
    String title, {
    String? subtitle,
    String? value,
    required IconData icon,
    required (Color, Color) tint,
    required VoidCallback action,
  }) {
    final palette = _palette;
    return EiTap(
      ios: ios,
      radius: 0,
      onTap: app.busy ? null : action,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Container(
                width: ios ? 32 : 40,
                height: ios ? 32 : 40,
                decoration: BoxDecoration(
                  color: palette.dark
                      ? tint.$2.withValues(alpha: .22)
                      : tint.$1,
                  borderRadius: BorderRadius.circular(ios ? 9 : 12),
                ),
                child: Icon(
                  icon,
                  size: ios ? 18 : 20,
                  color: palette.dark ? tint.$1 : tint.$2,
                ),
              ),
              SizedBox(width: ios ? 14 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: ios ? 16 : 15,
                        fontWeight: ios ? FontWeight.w400 : FontWeight.w600,
                        color: palette.text,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: palette.muted),
                      ),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                Text(value, style: TextStyle(color: palette.muted)),
              ],
              const SizedBox(width: 4),
              Icon(
                ios ? CupertinoIcons.chevron_forward : Icons.chevron_right,
                size: 18,
                color: palette.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  int? _count(Object? value) => value is int ? value : null;

  Widget _statusChip(String label, {required bool active}) => EiPill(
    label,
    background: active ? Ei.lime : _palette.chip,
    foreground: active ? Ei.navy : _palette.muted,
  );

  Widget _summaryRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w600, color: _palette.text),
          ),
        ),
        const SizedBox(width: 8),
        Text(value, style: TextStyle(color: _palette.muted)),
      ],
    ),
  );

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

/// The check-in ring on the navy header: time worked against the shift.
class _HeroRing extends StatefulWidget {
  const _HeroRing({required this.attendance, required this.size});

  final Attendance? attendance;
  final double size;

  @override
  State<_HeroRing> createState() => _HeroRingState();
}

class _HeroRingState extends State<_HeroRing> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _HeroRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attendance != widget.attendance) _sync();
  }

  void _sync() {
    _ticker?.cancel();
    if (widget.attendance?.checkedIn == true) {
      _ticker = Timer.periodic(
        const Duration(seconds: 30),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final attendance = widget.attendance;
    final worked = attendance?.workDuration;
    final schedule = attendance?.scheduledMinutes ?? 0;
    final progress = schedule > 0 && worked != null
        ? (worked.inSeconds / (schedule * 60)).clamp(0.0, 1.0)
        : 0.0;
    final label = worked == null
        ? '—'
        : '${worked.inHours.toString().padLeft(2, '0')}:${(worked.inMinutes % 60).toString().padLeft(2, '0')}';
    final big = widget.size > 110;
    return Semantics(
      label: worked == null
          ? 'Time at work unavailable'
          : 'Worked ${worked.inHours} hours ${worked.inMinutes % 60} minutes',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _RingPainter(
            progress: progress,
            track: const Color(0x1fffffff),
            foreground: Ei.lime,
            width: big ? 10 : 8,
            tip: Colors.white,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: big ? 30 : 20,
                    fontWeight: big ? FontWeight.w600 : FontWeight.w700,
                    letterSpacing: -.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (schedule > 0)
                  Text(
                    'of ${schedule ~/ 60}h${schedule % 60 == 0 ? '' : ' ${schedule % 60}m'}',
                    style: TextStyle(
                      fontSize: big ? 11 : 10,
                      color: Ei.onNavyMuted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
    this.width = 13,
    this.tip = workspaceLime,
  });

  final double progress;
  final Color track;
  final Color foreground;
  final double width;
  final Color tip;

  @override
  void paint(Canvas canvas, Size size) {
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
    final tipCenter =
        center +
        Offset(math.cos(start + sweep), math.sin(start + sweep)) * radius;
    canvas.drawCircle(tipCenter, width / 2, Paint()..color = tip);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.track != track ||
      oldDelegate.foreground != foreground ||
      oldDelegate.width != width ||
      oldDelegate.tip != tip;
}
