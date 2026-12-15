import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import 'package:employee_attendance/app/attendance_controller.dart';
import 'package:employee_attendance/core/widgets/ei_design.dart';
import 'package:employee_attendance/core/widgets/employee_action_button.dart';
import 'package:employee_attendance/features/views/workspace/employee_workspace.dart';
import 'package:employee_attendance/models/platform_session.dart';
import 'package:employee_attendance/theme/ei_theme.dart';

part 'widgets/code_boxes.dart';
part 'widgets/sign_in_preview.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({
    super.key,
    required this.controller,
    required this.ios,
    required this.themeMode,
    required this.onThemeChanged,
  });

  final AttendanceController controller;
  final bool ios;
  final ThemeMode themeMode;
  final Future<bool> Function(ThemeMode) onThemeChanged;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen>
    with WidgetsBindingObserver {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  late AppStep _previousStep;
  Timer? _resendTimer;
  int _resendLeft = 0;
  AttendanceController get app => widget.controller;
  bool get ios => widget.ios;

  @override
  void initState() {
    super.initState();
    _previousStep = app.step;
    app.addListener(_onChange);
    WidgetsBinding.instance.addObserver(this);
    unawaited(app.start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    app.removeListener(_onChange);
    app.dispose();
    _email.dispose();
    _code.dispose();
    _codeFocus.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && app.step == AppStep.attendance) {
      unawaited(app.refresh());
    }
  }

  void _onChange() {
    if (_previousStep != app.step) {
      _code.clear();
      if (app.step == AppStep.login) _email.text = app.email;
      if (app.step == AppStep.code) _startResendCountdown();
      _previousStep = app.step;
    }
    if (mounted) setState(() {});
  }

  /// Waits 30 seconds before offering to send another code.
  void _startResendCountdown() {
    _resendTimer?.cancel();
    _resendLeft = 30;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _resendLeft--);
      if (_resendLeft <= 0) timer.cancel();
    });
  }

  void _resend() {
    _code.clear();
    _startResendCountdown();
    unawaited(app.resendCode());
  }

  bool get signedIn => app.session != null;

  @override
  Widget build(BuildContext context) {
    final session = app.session;
    if (app.step == AppStep.attendance && session?.active != null) {
      return EmployeeWorkspace(
        key: ValueKey(session!.activeId),
        controller: app,
        session: session,
        ios: ios,
        themeMode: widget.themeMode,
        onThemeChanged: widget.onThemeChanged,
      );
    }
    final insets = MediaQuery.paddingOf(context);
    final body = LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  insets.top + (ios ? 14 : 12),
                  20,
                  insets.bottom + 24,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(
                      0,
                      constraints.maxHeight - insets.vertical - 36 - 24,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: DefaultTextStyle.merge(
                          style: const TextStyle(color: Ei.onNavy),
                          child: _hero(context),
                        ),
                      ),
                      _card(context),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ios
          ? CupertinoPageScaffold(
              backgroundColor: Ei.navy,
              child: Stack(
                children: [
                  const Positioned.fill(child: EiWallGlow()),
                  Positioned.fill(child: body),
                ],
              ),
            )
          : Scaffold(
              backgroundColor: Ei.navy,
              body: CustomPaint(painter: const EiGridPainter(), child: body),
            ),
    );
  }

  /// The white card (Android) or Liquid Glass card (iOS) holding the form.
  Widget _card(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    final radius = BorderRadius.circular(ios ? 32 : 28);
    final content = Padding(
      padding: const EdgeInsets.all(20),
      child: _form(context),
    );
    if (!ios) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x2e000000),
              blurRadius: 30,
              offset: Offset(0, -8),
            ),
          ],
        ),
        child: content,
      );
    }
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.dark
                ? const Color(0xd919212b)
                : const Color(0x94ffffff),
            borderRadius: radius,
            border: Border.all(
              color: palette.dark
                  ? const Color(0x24ffffff)
                  : const Color(0xccffffff),
            ),
          ),
          child: content,
        ),
      ),
    );
  }

  /// The navy hero above the card: brand and headline, or the verify step.
  Widget _hero(BuildContext context) {
    final verifying =
        app.step == AppStep.code || app.step == AppStep.authenticator;
    if (verifying) return _verifyHero(context);
    final company = app.step == AppStep.company;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 44,
          child: Row(
            children: [
              const Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: EiWordmark(size: 19),
                ),
              ),
              const Spacer(),
              if (signedIn)
                EiTap(
                  ios: ios,
                  label: 'Log out',
                  radius: 22,
                  onTap: app.busy ? null : app.logout,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0x2effffff)),
                    ),
                    child: const Text(
                      'Log out',
                      style: TextStyle(
                        color: Ei.onNavy,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (app.step == AppStep.login) ...[
          const SizedBox(height: 22),
          _SignInPreview(ios: ios),
        ],
        SizedBox(height: app.step == AppStep.login ? 22 : 28),
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Ei.lime,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                company ? 'Your workspaces' : 'Hire to retire',
                style: TextStyle(
                  fontSize: 14,
                  color: ios ? const Color(0xd9ffffff) : Ei.onNavySoft,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            company
                ? 'Choose the company you work for today.'
                : 'One system for every person, from first application to last day.',
            style: TextStyle(
              color: Ei.onNavy,
              fontSize: 26,
              height: 31 / 26,
              fontWeight: ios ? FontWeight.w700 : FontWeight.w600,
              letterSpacing: -.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _verifyHero(BuildContext context) {
    final mfa = app.step == AppStep.authenticator;
    final soft = ios ? const Color(0xccffffff) : const Color(0xffc9d1e1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 44,
          child: Row(
            children: [
              EiHeaderButton(
                ios: ios,
                label: mfa ? 'Start over' : 'Back to sign in',
                onPressed: app.busy ? null : app.changeEmail,
                child: Icon(
                  ios ? CupertinoIcons.back : Icons.chevron_left_rounded,
                  size: 22,
                  color: Ei.onNavy,
                ),
              ),
              const Spacer(),
              EiPill(
                'Step 2 of 2',
                height: 36,
                fontSize: ios ? 14 : 13,
                background: ios
                    ? const Color(0x21ffffff)
                    : const Color(0x14ffffff),
                foreground: ios ? Ei.onNavy : Ei.onNavySoft,
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Ei.lime,
              borderRadius: BorderRadius.circular(ios ? 18 : 16),
            ),
            child: Icon(
              mfa
                  ? (ios ? CupertinoIcons.lock : Icons.lock_outline_rounded)
                  : (ios ? CupertinoIcons.mail : Icons.mail_outline_rounded),
              color: Ei.navy,
              size: 26,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            mfa ? 'Two-step verification' : 'Check your inbox',
            style: TextStyle(
              color: Ei.onNavy,
              fontSize: ios ? 30 : 28,
              height: 1.2,
              fontWeight: ios ? FontWeight.w700 : FontWeight.w600,
              letterSpacing: -.5,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text.rich(
          mfa
              ? const TextSpan(
                  text: 'Enter the six-digit code from your authenticator app.',
                )
              : TextSpan(
                  text: 'We sent a 6-digit code to ',
                  children: [
                    TextSpan(
                      text: app.email,
                      style: const TextStyle(
                        color: Ei.onNavy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const TextSpan(text: '.'),
                  ],
                ),
          style: TextStyle(
            fontSize: ios ? 16 : 15,
            height: 22 / 15,
            color: soft,
          ),
        ),
        if (!mfa) ...[
          const SizedBox(height: 18),
          EiGlass(
            ios: ios,
            radius: ios ? 22 : 18,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    ios ? CupertinoIcons.info : Icons.info_outline_rounded,
                    size: 18,
                    color: soft,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Can't find it? Check your spam folder, or ask your workspace admin to confirm your email is invited.",
                    style: TextStyle(
                      fontSize: ios ? 14 : 13,
                      height: 19 / 13,
                      color: ios ? const Color(0xe0ffffff) : soft,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// The sign-in sheet or glass card.
  Widget _form(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (app.message case final String message) ...[
              _message(context, message),
              if (app.showLocationSettings)
                _secondary(
                  'Open Settings',
                  app.busy ? null : Geolocator.openAppSettings,
                ),
              const SizedBox(height: 16),
            ],
            ...switch (app.step) {
              AppStep.loading => [
                _title(context, 'Opening your workspace'),
                const SizedBox(height: 20),
                if (app.busy) _progress() else _primary('Try again', app.start),
              ],
              AppStep.login => _login(context),
              AppStep.code || AppStep.authenticator => _verify(context),
              AppStep.company => _companies(context),
              AppStep.attendance => const <Widget>[],
            },
            if (app.busy && app.step != AppStep.loading) ...[
              const SizedBox(height: 20),
              _progress(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _title(BuildContext context, String value) => Semantics(
    header: true,
    child: Text(
      value,
      style: TextStyle(
        fontSize: 21,
        height: 26 / 21,
        fontWeight: ios ? FontWeight.w700 : FontWeight.w600,
        letterSpacing: -.4,
        color: EiPalette.of(context, ios: ios).text,
      ),
    ),
  );

  List<Widget> _login(BuildContext context) => [
    _title(context, 'Sign in to your workspace'),
    const SizedBox(height: 4),
    _description(
      context,
      "We'll send you a one-time code, no password needed.",
    ),
    const SizedBox(height: 14),
    AutofillGroup(
      child: _input(
        context,
        controller: _email,
        label: 'Work email',
        keyboard: TextInputType.emailAddress,
        hints: const [AutofillHints.email],
        submit: _requestCode,
      ),
    ),
    SizedBox(height: ios ? 12 : 14),
    _primary(
      'Continue with email',
      app.busy ? null : _requestCode,
      arrow: true,
    ),
  ];

  List<Widget> _verify(BuildContext context) {
    final mfa = app.step == AppStep.authenticator;
    final palette = EiPalette.of(context, ios: ios);
    final linkColor = ios && !palette.dark
        ? const Color(0xff0b57d0)
        : palette.text;
    return [
      Text(
        mfa ? 'Authenticator code' : 'One-time code',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ios || palette.dark
              ? _secondaryText(context)
              : const Color(0xff334155),
        ),
      ),
      const SizedBox(height: 8),
      _CodeBoxes(
        controller: _code,
        focusNode: _codeFocus,
        enabled: !app.busy,
        ios: ios,
        autofill: !mfa,
        onSubmitted: _verifyCode,
      ),
      const SizedBox(height: 16),
      ValueListenableBuilder(
        valueListenable: _code,
        builder: (context, value, _) => _primary(
          mfa ? 'Verify' : 'Verify and sign in',
          app.busy || value.text.length != 6 ? null : _verifyCode,
        ),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          if (!mfa)
            if (_resendLeft > 0)
              Semantics(
                liveRegion: true,
                child: Text(
                  'Resend in 0:${_resendLeft.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    fontSize: 14,
                    color: _secondaryText(context),
                  ),
                ),
              )
            else
              _link('Resend code', app.busy ? null : _resend, linkColor),
          const Spacer(),
          _link(
            mfa ? 'Start over' : 'Use a different email',
            app.busy ? null : app.changeEmail,
            linkColor,
          ),
        ],
      ),
    ];
  }

  List<Widget> _companies(BuildContext context) {
    final companies = app.session?.companies ?? const [];
    final palette = EiPalette.of(context, ios: ios);
    return [
      if (app.session?.account case final PlatformAccount account
          when account.name.isNotEmpty || account.email.isNotEmpty) ...[
        _identity(context, account),
        const SizedBox(height: 18),
      ],
      _title(context, 'Choose company'),
      const SizedBox(height: 8),
      _description(context, 'Choose a company to open its employee workspace.'),
      const SizedBox(height: 18),
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(ios ? 22 : 18),
          border: Border.all(color: palette.line),
        ),
        child: EiGroup(
          ios: ios,
          children: [
            for (final company in companies)
              EiTap(
                ios: ios,
                radius: 0,
                onTap: app.busy ? null : () => app.chooseCompany(company.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Ei.limeTint.$1,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          ios
                              ? CupertinoIcons.building_2_fill
                              : Icons.business_rounded,
                          size: 19,
                          color: Ei.limeTint.$2,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          company.name,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: palette.text,
                          ),
                        ),
                      ),
                      Icon(
                        ios
                            ? CupertinoIcons.chevron_forward
                            : Icons.chevron_right,
                        size: 18,
                        color: palette.muted,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      if (app.session?.active != null)
        _secondary(
          'Back to workspace',
          app.busy ? null : app.returnToAttendance,
        ),
    ];
  }

  Widget _identity(BuildContext context, PlatformAccount account) {
    final palette = EiPalette.of(context, ios: ios);
    final label = account.name.isEmpty ? account.email : account.name;
    final initials = eiInitials(
      account.name.isEmpty ? account.email : account.name,
    );
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Ei.lime,
            shape: BoxShape.circle,
          ),
          child: Text(
            initials,
            style: const TextStyle(
              color: Ei.navy,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                ),
              ),
              if (account.name.isNotEmpty && account.email.isNotEmpty)
                _description(context, account.email),
            ],
          ),
        ),
      ],
    );
  }

  Widget _input(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required TextInputType keyboard,
    required List<String> hints,
    required VoidCallback submit,
    List<TextInputFormatter>? formatters,
  }) {
    final palette = EiPalette.of(context, ios: ios);
    final labelText = Text(
      label,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: ios || palette.dark
            ? _secondaryText(context)
            : const Color(0xff334155),
      ),
    );
    final mailIcon = Icon(
      ios ? CupertinoIcons.mail : Icons.mail_outline_rounded,
      size: 18,
      color: palette.muted,
    );
    if (ios) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          labelText,
          const SizedBox(height: 6),
          CupertinoTextField(
            controller: controller,
            enabled: !app.busy,
            placeholder: 'you@company.com',
            keyboardType: keyboard,
            autofillHints: hints,
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: formatters,
            style: TextStyle(fontSize: 17, color: palette.text),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: palette.dark
                  ? const Color(0xff232c38)
                  : const Color(0xe6ffffff),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x2e3c3c43)),
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => submit(),
          ),
        ],
      );
    }
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: palette.dark ? palette.line : Ei.fieldLine),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        labelText,
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: !app.busy,
          style: TextStyle(fontSize: 16, color: palette.text),
          decoration: InputDecoration(
            hintText: 'you@company.com',
            filled: true,
            fillColor: palette.dark ? Ei.darkChip : Ei.field,
            prefixIcon: mailIcon,
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: BorderSide(color: palette.primary, width: 1.5),
            ),
          ),
          keyboardType: keyboard,
          autofillHints: hints,
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: formatters,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => submit(),
        ),
      ],
    );
  }

  /// Secondary text on the sign-in card; darker on iOS glass to stay legible.
  Color _secondaryText(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    return ios && !palette.dark ? const Color(0xff3c3c43) : palette.muted;
  }

  Widget _description(BuildContext context, String value) => Text(
    value,
    style: TextStyle(
      color: _secondaryText(context),
      fontSize: 14,
      height: 19 / 14,
    ),
  );

  Widget _message(BuildContext context, String message) {
    final dark = EiPalette.of(context, ios: ios).dark;
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(
          color: dark ? const Color(0xffff8a80) : Ei.error,
          fontWeight: FontWeight.w500,
          height: 1.35,
        ),
      ),
    );
  }

  Widget _primary(String label, VoidCallback? action, {bool arrow = false}) =>
      EiButton(
        ios: ios,
        label: label,
        onPressed: action,
        height: 52,
        radius: ios ? null : 14,
        trailingIcon: arrow
            ? (ios ? CupertinoIcons.arrow_right : Icons.arrow_forward_rounded)
            : null,
        iconColor: arrow && !EiPalette.of(context, ios: ios).dark
            ? Ei.lime
            : null,
      );

  Widget _secondary(String label, VoidCallback? action) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: EmployeeActionButton(label: label, ios: ios, onPressed: action),
  );

  Widget _link(String label, VoidCallback? action, [Color? color]) {
    final palette = EiPalette.of(context, ios: ios);
    return EiTap(
      ios: ios,
      onTap: action,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: action == null ? palette.muted : (color ?? palette.text),
          ),
        ),
      ),
    );
  }

  Widget _progress() => Center(
    child: ios
        ? const CupertinoActivityIndicator()
        : const CircularProgressIndicator(),
  );

  void _requestCode() {
    FocusScope.of(context).unfocus();
    unawaited(app.sendCode(_email.text));
  }

  void _verifyCode() {
    FocusScope.of(context).unfocus();
    unawaited(app.verify(_code.text));
  }
}
