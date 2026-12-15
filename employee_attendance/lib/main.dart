import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'attendance_controller.dart';
import 'ei_design.dart';
import 'employee_action_button.dart';
import 'employee_workspace.dart';
import 'platform_api.dart';

const _brandNavy = Ei.navy;
const _brandLime = Ei.lime;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final server = PlatformApi.configuredServer();
    runApp(
      AttendanceApp(
        controller: AttendanceController(
          PlatformApi(server, http.Client(), SecureSessionStore(server)),
        ),
      ),
    );
  } on FormatException catch (error) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(error.message),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AttendanceApp extends StatefulWidget {
  const AttendanceApp({super.key, required this.controller, this.platform});

  final AttendanceController controller;
  final TargetPlatform? platform;

  @override
  State<AttendanceApp> createState() => _AttendanceAppState();
}

class _AttendanceAppState extends State<AttendanceApp> {
  static const _storage = FlutterSecureStorage();
  static const _themeKey = 'einstellen.ui.theme';
  late ThemeMode _themeMode;
  Future<void> _themeWrite = Future.value();
  bool _themeSelected = false;

  bool get _isIOS =>
      (widget.platform ?? defaultTargetPlatform) == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _themeMode = _isIOS ? ThemeMode.light : ThemeMode.system;
    unawaited(_restoreTheme());
  }

  Future<void> _restoreTheme() async {
    try {
      final stored = await _storage.read(key: _themeKey);
      if (!mounted || _themeSelected) return;
      for (final mode in ThemeMode.values) {
        if (mode.name == stored) {
          setState(() => _themeMode = mode);
          return;
        }
      }
    } on PlatformException {
      // Keep the default when the device's preference store is unavailable.
    } on MissingPluginException {
      // Keep the default in widget previews without native plugins.
    }
  }

  Future<bool> _setTheme(ThemeMode mode) async {
    _themeSelected = true;
    setState(() => _themeMode = mode);
    bool saved = false;
    _themeWrite = _themeWrite.then((_) async {
      try {
        await _storage.write(key: _themeKey, value: mode.name);
        saved = true;
      } on PlatformException {
        // The selected theme still applies to the running app.
      } on MissingPluginException {
        // The selected theme still applies in widget previews.
      }
    });
    await _themeWrite;
    return saved;
  }

  @override
  Widget build(BuildContext context) {
    final screen = AttendanceScreen(
      controller: widget.controller,
      ios: _isIOS,
      themeMode: _themeMode,
      onThemeChanged: _setTheme,
    );
    if (_isIOS) {
      return CupertinoApp(
        title: 'Einstellen Attendance',
        debugShowCheckedModeBanner: false,
        theme: CupertinoThemeData(
          brightness: switch (_themeMode) {
            ThemeMode.light => Brightness.light,
            ThemeMode.dark => Brightness.dark,
            ThemeMode.system => null,
          },
          primaryColor: const CupertinoDynamicColor.withBrightness(
            color: _brandNavy,
            darkColor: _brandLime,
          ),
          primaryContrastingColor: const CupertinoDynamicColor.withBrightness(
            color: CupertinoColors.white,
            darkColor: _brandNavy,
          ),
          scaffoldBackgroundColor: const CupertinoDynamicColor.withBrightness(
            color: Ei.iosCanvas,
            darkColor: Ei.darkCanvas,
          ),
          barBackgroundColor: const CupertinoDynamicColor.withBrightness(
            color: Color(0xe8ffffff),
            darkColor: Color(0xe1252e3a),
          ),
        ),
        home: screen,
      );
    }
    return MaterialApp(
      title: 'Einstellen Attendance',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _brandNavy,
        ).copyWith(primary: _brandNavy, onPrimary: Colors.white),
        scaffoldBackgroundColor: Ei.canvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: Ei.navy,
          foregroundColor: Colors.white,
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _brandNavy,
          brightness: Brightness.dark,
        ).copyWith(primary: _brandLime, onPrimary: _brandNavy),
        scaffoldBackgroundColor: Ei.darkCanvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: Ei.navy,
          foregroundColor: Colors.white,
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        useMaterial3: true,
      ),
      home: screen,
    );
  }
}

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
      _previousStep = app.step;
    }
    if (mounted) setState(() {});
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
    final palette = EiPalette.of(context, ios: ios);
    final body = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 880) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: EiHeader(
                  ios: ios,
                  rounded: false,
                  padding: const EdgeInsets.fromLTRB(64, 56, 64, 56),
                  child: Center(child: _hero(context, wide: true)),
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: ios ? palette.canvas : palette.surface,
                  child: SafeArea(
                    child: Center(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.all(56),
                        child: _form(context),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        final scroll = SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: ios
                ? _iosLayout(context)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EiHeader(
                        ios: false,
                        rounded: false,
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 56),
                        child: _hero(context),
                      ),
                      _androidSheet(context),
                    ],
                  ),
          ),
        );
        return ios
            ? Stack(
                children: [
                  const Positioned.fill(child: ColoredBox(color: Ei.navy)),
                  const Positioned.fill(child: EiWallGlow()),
                  Positioned.fill(child: scroll),
                ],
              )
            : scroll;
      },
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ios
          ? CupertinoPageScaffold(backgroundColor: Ei.navy, child: body)
          : Scaffold(backgroundColor: palette.surface, body: body),
    );
  }

  /// Android and mobile web: a white sheet sliding over the navy hero.
  Widget _androidSheet(BuildContext context) {
    final palette = EiPalette.of(context, ios: false);
    return Transform.translate(
      offset: const Offset(0, -28),
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1f0b1736),
              blurRadius: 24,
              offset: Offset(0, -8),
            ),
          ],
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xffd5dae3),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 22),
            _form(context),
          ],
        ),
      ),
    );
  }

  /// iOS: the glowing wall with a Liquid Glass sign-in card.
  Widget _iosLayout(BuildContext context) {
    final palette = EiPalette.of(context, ios: true);
    final padding = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        padding.top + 16,
        20,
        padding.bottom + 20,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: _hero(context),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.dark
                      ? const Color(0xeb19212b)
                      : const Color(0xf0ffffff),
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: palette.dark
                        ? const Color(0x24ffffff)
                        : const Color(0xe6ffffff),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: _form(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The navy hero: brand, step and headline.
  Widget _hero(BuildContext context, {bool wide = false}) {
    final verifying =
        app.step == AppStep.code || app.step == AppStep.authenticator;
    final mfa = app.step == AppStep.authenticator;
    final topRow = SizedBox(
      height: 44,
      child: Row(
        children: [
          if (verifying && !app.busy)
            EiHeaderButton(
              ios: ios,
              label: mfa ? 'Start over' : 'Back to sign in',
              onPressed: app.changeEmail,
              child: Icon(
                ios ? CupertinoIcons.chevron_back : Icons.chevron_left_rounded,
                size: 22,
                color: Ei.onNavy,
              ),
            ),
          if (verifying) const Spacer(),
          const Flexible(
            flex: 3,
            child: FittedBox(fit: BoxFit.scaleDown, child: EiWordmark()),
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
            )
          else if (verifying)
            const SizedBox(width: 44),
        ],
      ),
    );
    final headline = TextStyle(
      color: Ei.onNavy,
      fontSize: wide ? 40 : 26,
      height: wide ? 1.2 : 1.23,
      fontWeight: ios ? FontWeight.w700 : FontWeight.w600,
      letterSpacing: -.5,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        topRow,
        if (verifying) ...[
          const SizedBox(height: 28),
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Ei.lime,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  mfa
                      ? (ios ? CupertinoIcons.lock : Icons.lock_outline_rounded)
                      : (ios
                            ? CupertinoIcons.mail
                            : Icons.mail_outline_rounded),
                  color: Ei.navy,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Step 2 of 2',
                      style: TextStyle(fontSize: 13, color: Ei.onNavyMuted),
                    ),
                    const SizedBox(height: 2),
                    Semantics(
                      header: true,
                      child: Text(
                        mfa ? 'Two-step verification' : 'Check your inbox',
                        style: headline.copyWith(fontSize: wide ? 34 : 24),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text.rich(
            mfa
                ? const TextSpan(
                    text:
                        'Enter the six-digit code from your authenticator app.',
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
                    ],
                  ),
            style: const TextStyle(
              fontSize: 15,
              height: 1.45,
              color: Ei.onNavySoft,
            ),
          ),
        ] else ...[
          const SizedBox(height: 28),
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
              Text(
                app.step == AppStep.company
                    ? 'Your workspaces'
                    : 'Hire to retire',
                style: const TextStyle(fontSize: 13, color: Ei.onNavySoft),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            header: true,
            child: Text(
              app.step == AppStep.company
                  ? 'Choose the company you work for today.'
                  : 'One system for every person, from first application to last day.',
              style: headline,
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
        fontSize: ios ? 21 : 24,
        height: 1.25,
        fontWeight: ios ? FontWeight.w700 : FontWeight.w600,
        letterSpacing: -.4,
        color: EiPalette.of(context, ios: ios).text,
      ),
    ),
  );

  List<Widget> _login(BuildContext context) => [
    _title(context, 'Sign in to your workspace'),
    const SizedBox(height: 8),
    _description(
      context,
      ios
          ? "We'll send you a one-time code, no password needed."
          : "Enter your work email. We'll send you a one-time code, no password needed.",
    ),
    SizedBox(height: ios ? 14 : 24),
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
    return [
      Text(
        'Enter the code',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: palette.text,
        ),
      ),
      const SizedBox(height: 10),
      _CodeBoxes(
        controller: _code,
        focusNode: _codeFocus,
        enabled: !app.busy,
        ios: ios,
        autofill: !mfa,
        onSubmitted: _verifyCode,
      ),
      const SizedBox(height: 18),
      ValueListenableBuilder(
        valueListenable: _code,
        builder: (context, value, _) => _primary(
          mfa ? 'Verify' : 'Verify and sign in',
          app.busy || value.text.length != 6 ? null : _verifyCode,
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!mfa) _link('Resend code', app.busy ? null : app.resendCode),
          _link(
            mfa ? 'Start over' : 'Use a different email',
            app.busy ? null : app.changeEmail,
          ),
        ],
      ),
      if (!mfa) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.chip,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                ios ? CupertinoIcons.info : Icons.info_outline_rounded,
                size: 18,
                color: palette.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Can't find it? Check your spam folder, or ask your workspace admin to confirm your email is invited.",
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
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
        fontSize: ios ? 13 : 14,
        fontWeight: ios ? FontWeight.w600 : FontWeight.w500,
        color: ios ? palette.muted : palette.text,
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
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          enabled: !app.busy,
          style: TextStyle(fontSize: 16, color: palette.text),
          decoration: InputDecoration(
            hintText: 'you@company.com',
            filled: true,
            fillColor: palette.dark ? Ei.darkChip : Ei.field,
            prefixIcon: mailIcon,
            contentPadding: const EdgeInsets.symmetric(vertical: 17),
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

  Widget _description(BuildContext context, String value) => Text(
    value,
    style: TextStyle(
      color: EiPalette.of(context, ios: ios).muted,
      fontSize: ios ? 14 : 15,
      height: 1.4,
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
        height: 54,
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

  Widget _link(String label, VoidCallback? action) {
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
            color: action == null ? palette.muted : palette.text,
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

/// Six code boxes over one invisible text field, so paste and one-time code
/// autofill keep working.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.ios,
    required this.autofill,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final bool ios;
  final bool autofill;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final palette = EiPalette.of(context, ios: ios);
    return Semantics(
      label: 'Six-digit code',
      textField: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? focusNode.requestFocus : null,
        child: Stack(
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([controller, focusNode]),
              builder: (context, _) {
                final text = controller.text;
                return ExcludeSemantics(
                  child: Row(
                    children: [
                      for (var i = 0; i < 6; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _box(
                            palette,
                            i < text.length ? text[i] : '',
                            focusNode.hasFocus &&
                                (i == text.length ||
                                    (text.length == 6 && i == 5)),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: EditableText(
                  controller: controller,
                  focusNode: focusNode,
                  readOnly: !enabled,
                  autofocus: true,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  style: const TextStyle(fontSize: 1, color: Color(0x00000000)),
                  cursorColor: const Color(0x00000000),
                  backgroundCursorColor: const Color(0x00000000),
                  keyboardType: TextInputType.number,
                  autofillHints: autofill
                      ? const [AutofillHints.oneTimeCode]
                      : const [],
                  autocorrect: false,
                  enableSuggestions: false,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (controller.text.length == 6) onSubmitted();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _box(EiPalette palette, String digit, bool active) => Container(
    height: 60,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: digit.isNotEmpty || active
          ? palette.surface
          : (palette.dark ? Ei.darkChip : Ei.field),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: digit.isNotEmpty || active
            ? palette.primary
            : (palette.dark ? palette.line : Ei.fieldLine),
        width: digit.isNotEmpty || active ? 1.5 : 1,
      ),
    ),
    child: Text(
      digit,
      style: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: palette.text,
      ),
    ),
  );
}
