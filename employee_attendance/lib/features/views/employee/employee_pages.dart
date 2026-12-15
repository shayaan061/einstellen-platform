import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:employee_attendance/core/network/json.dart';
import 'package:employee_attendance/core/network/platform_api.dart';
import 'package:employee_attendance/core/widgets/ei_design.dart';
import 'package:employee_attendance/core/widgets/employee_action_button.dart';
import 'package:employee_attendance/features/views/attendance/attendance_calendar.dart';
import 'package:employee_attendance/models/attendance.dart';
import 'package:employee_attendance/models/platform_session.dart';
import 'package:employee_attendance/theme/ei_theme.dart';

part 'widgets/employee_content.dart';
part 'widgets/employee_forms.dart';
part 'time_off/employee_leave.dart';

enum EmployeePage {
  home(
    'Home',
    'People',
    'hrms/me/home/',
    '/me',
    Icons.home_outlined,
    CupertinoIcons.house,
  ),
  profile(
    'Profile',
    'People',
    'hrms/me/',
    '/me/profile',
    Icons.person_outline,
    CupertinoIcons.person,
  ),
  assets(
    'Assets',
    'People',
    'hrms/me/assets/',
    '/me/profile',
    Icons.devices_outlined,
    CupertinoIcons.device_laptop,
    feature: 'hrms.assets',
  ),
  corrections(
    'Attendance corrections',
    'People',
    'hrms/me/attendance/',
    '/me/attendance',
    Icons.edit_calendar_outlined,
    CupertinoIcons.calendar,
    feature: 'hrms.attendance',
  ),
  leave(
    'Time off',
    'People',
    'hrms/me/leave/',
    '/leave?tab=mine',
    Icons.event_outlined,
    CupertinoIcons.calendar,
    feature: 'hrms.leave',
  ),
  requests(
    'My requests',
    'People',
    'hrms/me/tickets/',
    '/me/requests',
    Icons.chat_bubble_outline,
    CupertinoIcons.chat_bubble,
    feature: 'hrms.helpdesk',
  ),
  learning(
    'My learning',
    'People',
    'hrms/me/learning/',
    '/me/learning',
    Icons.school_outlined,
    CupertinoIcons.book,
    feature: 'hrms.elevate',
  ),
  exit(
    'Exit',
    'People',
    'hrms/me/exit/',
    '/me/exit',
    Icons.logout,
    CupertinoIcons.square_arrow_right,
    feature: 'hrms.exits',
  ),
  directory(
    'Directory',
    'People',
    'hrms/directory/',
    '/directory',
    Icons.contacts_outlined,
    CupertinoIcons.person_2,
  ),
  org(
    'Org chart',
    'People',
    'hrms/org-chart/',
    '/org-chart',
    Icons.account_tree_outlined,
    CupertinoIcons.person_3,
  ),
  approvals(
    'Approvals',
    'Account',
    'approvals/pending/',
    '/approvals',
    Icons.fact_check_outlined,
    CupertinoIcons.checkmark_circle,
  ),
  salary(
    'My salary',
    'Pay',
    'payroll/me/salary/',
    '/me/salary',
    Icons.account_balance_wallet_outlined,
    CupertinoIcons.money_dollar,
  ),
  payslips(
    'Payslips',
    'Pay',
    'payroll/me/payslips/',
    '/me/payslips',
    Icons.receipt_long_outlined,
    CupertinoIcons.doc_text,
  ),
  tax(
    'Tax',
    'Pay',
    'payroll/me/declaration/',
    '/me/tax',
    Icons.calculate_outlined,
    CupertinoIcons.number,
    feature: 'payroll.tds_declarations',
  ),
  form16(
    'Form 16',
    'Pay',
    'payroll/me/form16/',
    '/me/form16',
    Icons.description_outlined,
    CupertinoIcons.doc,
  ),
  expenses(
    'My expenses',
    'Finance',
    'finance/me/expenses/',
    '/me/expenses',
    Icons.receipt_outlined,
    CupertinoIcons.doc_plaintext,
    feature: 'finance.expenses',
  ),
  advances(
    'My advances',
    'Finance',
    'finance/me/advances/',
    '/me/advances',
    Icons.payments_outlined,
    CupertinoIcons.creditcard,
    feature: 'finance.expenses',
  ),
  security(
    'Security',
    'Account',
    'me/security/',
    '/me/security',
    Icons.security,
    CupertinoIcons.lock_shield,
  );

  const EmployeePage(
    this.title,
    this.group,
    this.path,
    this.web,
    this.androidIcon,
    this.iosIcon, {
    this.feature,
  });

  final String title;
  final String group;
  final String path;
  final String web;
  final IconData androidIcon;
  final IconData iosIcon;
  final String? feature;

  bool visible(PlatformSession session) => switch (group) {
    'People' => session.permits('hrms', feature: feature),
    'Pay' => session.permits('payroll', feature: feature),
    'Finance' => session.permits('finance', feature: feature),
    _ => true,
  };
}

extension on EmployeePage {
  /// The header eyebrow and description from the Einstellen.AI design.
  (String, String?) get intro => switch (this) {
    EmployeePage.leave => ('TIME', 'Your balances, requests and holidays.'),
    EmployeePage.learning => ('ME', 'Training your company has given you.'),
    EmployeePage.requests => (
      'ME',
      'Ask for a letter, report a laptop problem, query your pay.',
    ),
    EmployeePage.payslips => (
      'ME',
      'Your pay for each month once HR publishes it.',
    ),
    EmployeePage.salary => (
      'ME',
      'Your cost to company (CTC) and how it splits.',
    ),
    EmployeePage.tax => (
      'ME',
      "Choose your regime, declare what you'll claim and upload proofs.",
    ),
    EmployeePage.form16 => (
      'ME',
      'Your salary and the tax deducted from it, for filing your income tax return.',
    ),
    EmployeePage.expenses => ('ME', 'Claim back what you spent for work.'),
    EmployeePage.advances => (
      'ME',
      'An advance on your salary, before payday.',
    ),
    EmployeePage.approvals => (
      'INBOX',
      'Requests waiting for your decision. Each may pass through several approvers in order.',
    ),
    EmployeePage.directory || EmployeePage.org => ('PEOPLE', null),
    EmployeePage.security => ('ACCOUNT', null),
    _ => ('ME', null),
  };
}

Route<T> _route<T>(bool ios, WidgetBuilder builder) => ios
    ? CupertinoPageRoute<T>(builder: builder)
    : MaterialPageRoute<T>(builder: builder);

class EmployeeMenu extends StatelessWidget {
  const EmployeeMenu({
    super.key,
    required this.session,
    required this.api,
    required this.ios,
    required this.onSessionExpired,
  });

  final PlatformSession session;
  final PlatformApi api;
  final bool ios;
  final VoidCallback onSessionExpired;

  @override
  Widget build(BuildContext context) {
    const groups = {
      'Work': [
        EmployeePage.corrections,
        EmployeePage.approvals,
        EmployeePage.requests,
      ],
      'People': [
        EmployeePage.directory,
        EmployeePage.org,
        EmployeePage.learning,
      ],
      'Pay': [
        EmployeePage.salary,
        EmployeePage.payslips,
        EmployeePage.tax,
        EmployeePage.form16,
      ],
      'Finance': [EmployeePage.expenses, EmployeePage.advances],
      'Account': [
        EmployeePage.security,
        EmployeePage.assets,
        EmployeePage.exit,
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in groups.entries)
          if (group.value.any((page) => page.visible(session)))
            _Section(
              ios: ios,
              title: group.key,
              children: [
                for (final page in group.value.where(
                  (page) => page.visible(session),
                ))
                  _Tile(
                    ios: ios,
                    title: page.title,
                    icon: ios ? page.iosIcon : page.androidIcon,
                    onTap: () => Navigator.of(context).push(
                      _route<void>(
                        ios,
                        (_) => EmployeePageView(
                          page: page,
                          api: api,
                          ios: ios,
                          companyName: session.active!.name,
                          onSessionExpired: onSessionExpired,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
      ],
    );
  }
}

class EmployeePageView extends StatefulWidget {
  const EmployeePageView({
    super.key,
    required this.page,
    required this.api,
    required this.ios,
    required this.companyName,
    required this.onSessionExpired,
    this.embedded = false,
    this.bottomInset = 0,
  }) : _detail = null;

  const EmployeePageView._detail(
    this._detail, {
    required this.page,
    required this.api,
    required this.ios,
    required this.companyName,
    required this.onSessionExpired,
  }) : embedded = false,
       bottomInset = 0;

  final EmployeePage page;
  final PlatformApi api;
  final bool ios;
  final String companyName;
  final VoidCallback onSessionExpired;
  final bool embedded;
  final double bottomInset;
  final _Detail? _detail;

  @override
  State<EmployeePageView> createState() => _EmployeeScreenState();
}

enum _DetailKind { course, request, payslip, claim }

class _Detail {
  const _Detail(this.kind, this.title, this.path, this.web);

  final _DetailKind kind;
  final String title;
  final String path;
  final String web;
}

class _EmployeeScreenState extends State<EmployeePageView> {
  late Future<Object?> _result;
  bool _working = false;
  bool _expired = false;
  bool _showHolidays = false;

  void _selectLeavePanel(bool value) => setState(() => _showHolidays = value);
  String? _message;
  String _search = '';
  final _searchController = TextEditingController();

  bool get ios => widget.ios;
  EmployeePage get page => widget.page;
  PlatformApi get api => widget.api;

  @override
  void initState() {
    super.initState();
    _result = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<Object?> _load() async {
    try {
      final detail = widget._detail;
      if (detail != null) return await api.employee(detail.path);
      return switch (page) {
        EmployeePage.payslips || EmployeePage.form16 => await Future.wait([
          api.employee(page.path),
          api.employee('payroll/me/history/'),
        ]),
        EmployeePage.tax => await Future.wait([
          api.employee(page.path),
          api.employee('payroll/me/tax-projection/'),
        ]),
        EmployeePage.approvals => await Future.wait([
          api.employee(page.path),
          api.employee('approvals/sent/'),
        ]),
        EmployeePage.directory => await api.employee(
          page.path,
          query: {'q': _search},
        ),
        _ => await api.employee(page.path),
      };
    } on PlatformFailure catch (error) {
      _checkSession(error);
      rethrow;
    }
  }

  void _checkSession(PlatformFailure error) {
    if (!mounted || _expired || !error.isSessionExpired) return;
    _expired = true;
    widget.onSessionExpired();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _refresh() => setState(() {
    _message = null;
    _result = _load();
  });

  Future<void> _perform(
    Future<void> Function() action, {
    bool reload = true,
  }) async {
    if (_working) return;
    setState(() {
      _working = true;
      _message = null;
    });
    try {
      await action();
      if (mounted && reload) _refresh();
    } on PlatformFailure catch (error) {
      _checkSession(error);
      if (mounted) setState(() => _message = error.message);
    } on Exception {
      if (mounted) {
        setState(() => _message = 'Could not complete the request. Try again.');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _open(_Detail detail) => Navigator.of(context).push(
    _route<void>(
      ios,
      (_) => EmployeePageView._detail(
        detail,
        page: page,
        api: api,
        ios: ios,
        companyName: widget.companyName,
        onSessionExpired: widget.onSessionExpired,
      ),
    ),
  );

  Future<void> _chooseCorrectionDay(DateTime? date) async {
    await Navigator.of(context).push(
      _route<void>(
        ios,
        (_) => AttendanceCalendar(
          api: api,
          companyName: widget.companyName,
          initialDate: date ?? DateTime.now(),
          ios: ios,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
    if (mounted) _refresh();
  }

  void _openWeb() => _perform(() async {
    final uri = api.server.resolve(widget._detail?.web ?? page.web);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw const PlatformFailure('Could not open Platform in your browser.');
    }
  }, reload: false);

  Widget _pdfButton(
    String label,
    String path,
    String filename, {
    Map<String, String>? query,
  }) => Builder(
    builder: (context) => _button(
      label,
      () => _perform(() async {
        final bytes = await api.employeePdf(path, query: query);
        if (!context.mounted) return;
        final anchor = context.findRenderObject() as RenderBox?;
        final origin = anchor != null && anchor.hasSize
            ? anchor.localToGlobal(Offset.zero) & anchor.size
            : null;
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
            fileNameOverrides: [filename],
            sharePositionOrigin: origin,
          ),
        );
      }, reload: false),
    ),
  );

  Future<void> _confirm(
    String title,
    String message,
    Future<void> Function() action,
  ) async {
    final answer = ios
        ? await showCupertinoDialog<bool>(
            context: context,
            builder: (context) => CupertinoAlertDialog(
              title: Text(title),
              content: Text(message),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                CupertinoDialogAction(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(title),
                ),
              ],
            ),
          )
        : await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(title),
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(title),
                ),
              ],
            ),
          );
    if (answer == true && mounted) await _perform(action);
  }

  Widget _button(String title, VoidCallback? action, {bool primary = false}) =>
      EmployeeActionButton(
        label: title,
        onPressed: _working ? null : action,
        ios: ios,
        style: primary
            ? EmployeeActionStyle.primary
            : EmployeeActionStyle.secondary,
      );

  Widget _section(String title, List<Widget> children) =>
      _Section(ios: ios, title: title, children: children);

  Widget _tile(String title, {String? subtitle, VoidCallback? onTap}) =>
      _Tile(ios: ios, title: title, subtitle: subtitle, onTap: onTap);

  Widget _spinner() => Center(
    child: ios
        ? const CupertinoActivityIndicator()
        : const CircularProgressIndicator(),
  );

  @override
  Widget build(BuildContext context) {
    final detail = widget._detail;
    final title = detail?.title ?? page.title;
    final palette = EiPalette.of(context, ios: ios);
    final (eyebrow, subtitle) = detail == null
        ? page.intro
        : (page.title.toUpperCase(), null);
    final header = EiPageHeader(
      ios: ios,
      title: title,
      eyebrow: eyebrow,
      subtitle: subtitle,
      back: !widget.embedded,
      trailing: Flexible(
        child: EiPill(
          widget.companyName,
          height: 36,
          fontSize: 13,
          icon: ios ? CupertinoIcons.building_2_fill : Icons.business_rounded,
          background: const Color(0x14ffffff),
          foreground: Ei.onNavySoft,
        ),
      ),
    );
    final content = SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        bottom: widget.embedded
            ? widget.bottomInset
            : 24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (page == EmployeePage.directory) ...[
                      _DirectorySearch(
                        ios: ios,
                        controller: _searchController,
                        search: () {
                          _search = _searchController.text.trim();
                          _refresh();
                        },
                      ),
                      const SizedBox(height: 4),
                    ],
                    if (_message case final message?)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            message,
                            style: TextStyle(
                              color: palette.dark
                                  ? const Color(0xffff8a80)
                                  : Ei.error,
                            ),
                          ),
                        ),
                      ),
                    if (_working) _spinner(),
                    FutureBuilder<Object?>(
                      future: _result,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return Padding(
                            padding: const EdgeInsets.all(24),
                            child: _spinner(),
                          );
                        }
                        if (snapshot.hasError) {
                          final error = snapshot.error;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  error is PlatformFailure
                                      ? error.message
                                      : 'Could not load this page.',
                                  style: TextStyle(color: palette.text),
                                ),
                              ),
                              _button('Try again', _refresh),
                            ],
                          );
                        }
                        return DefaultTextStyle.merge(
                          style: TextStyle(color: palette.text),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _content(snapshot.data),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _button('Open on Platform website', _openWeb),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (widget.embedded) return content;
    return ios
        ? CupertinoPageScaffold(backgroundColor: palette.canvas, child: content)
        : Scaffold(backgroundColor: palette.canvas, body: content);
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.ios,
    required this.title,
    required this.children,
  });

  final bool ios;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EiSectionTitle(
        title,
        ios: ios,
        padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
      ),
      EiGroup(ios: ios, children: children),
    ],
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.ios,
    required this.title,
    this.subtitle,
    this.icon,
    this.onTap,
  });

  final bool ios;
  final String title;
  final String? subtitle;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    final leading = icon == null
        ? null
        : Container(
            width: ios ? 32 : 40,
            height: ios ? 32 : 40,
            decoration: BoxDecoration(
              color: palette.dark ? Ei.darkChip : Ei.limeTint.$1,
              borderRadius: BorderRadius.circular(ios ? 9 : 12),
            ),
            child: Icon(
              icon,
              size: ios ? 18 : 20,
              color: palette.dark ? Ei.lime : Ei.limeTint.$2,
            ),
          );
    if (ios) {
      return CupertinoListTile.notched(
        title: Text(
          title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: palette.text),
        ),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, maxLines: 4, overflow: TextOverflow.ellipsis),
        leading: leading,
        leadingSize: 32,
        onTap: onTap,
        trailing: onTap == null ? null : const CupertinoListTileChevron(),
      );
    }
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: palette.text,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: TextStyle(color: palette.muted)),
      leading: leading,
      onTap: onTap,
      trailing: onTap == null
          ? null
          : Icon(Icons.chevron_right, color: palette.muted),
    );
  }
}

class _DirectorySearch extends StatelessWidget {
  const _DirectorySearch({
    required this.ios,
    required this.controller,
    required this.search,
  });

  final bool ios;
  final TextEditingController controller;
  final VoidCallback search;

  @override
  Widget build(BuildContext context) => ios
      ? CupertinoSearchTextField(
          controller: controller,
          onSubmitted: (_) => search(),
          onSuffixTap: () {
            controller.clear();
            search();
          },
        )
      : TextField(
          controller: controller,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => search(),
          decoration: InputDecoration(
            hintText: 'Search directory',
            filled: true,
            fillColor: EiPalette.of(context, ios: false).surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide.none,
            ),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.arrow_forward_rounded),
              onPressed: search,
            ),
          ),
        );
}
