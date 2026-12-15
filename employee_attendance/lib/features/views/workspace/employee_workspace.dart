import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import 'package:employee_attendance/app/attendance_controller.dart';
import 'package:employee_attendance/core/network/json.dart';
import 'package:employee_attendance/core/widgets/ei_design.dart';
import 'package:employee_attendance/core/widgets/employee_action_button.dart';
import 'package:employee_attendance/features/views/attendance/attendance_calendar.dart';
import 'package:employee_attendance/features/views/employee/employee_pages.dart';
import 'package:employee_attendance/models/attendance.dart';
import 'package:employee_attendance/models/platform_session.dart';
import 'package:employee_attendance/theme/ei_theme.dart';

part 'views/home_view.dart';
part 'views/attendance_view.dart';
part 'views/me_view.dart';
part 'widgets/work_rings.dart';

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

  void _refreshHome() => setState(_loadHome);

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
