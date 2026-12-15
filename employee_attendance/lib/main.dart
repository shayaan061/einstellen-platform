import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import 'attendance_controller.dart';
import 'employee_action_button.dart';
import 'employee_workspace.dart';
import 'platform_api.dart';

const _brandNavy = Color(0xff0a152f);
const _brandLime = Color(0xffc7f84c);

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
            color: workspaceBackground,
            darkColor: Color(0xff10151c),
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
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _brandNavy,
          brightness: Brightness.dark,
        ).copyWith(primary: _brandLime, onPrimary: _brandNavy),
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

  String get title => switch (app.step) {
    AppStep.loading => 'Attendance',
    AppStep.login => 'Sign in to your workspace',
    AppStep.code => 'Check your email',
    AppStep.authenticator => 'Two-step verification',
    AppStep.company => 'Choose company',
    AppStep.attendance =>
      app.session?.canAttend == false ? 'Employee workspace' : 'Attendance',
  };

  bool get signedIn => app.session != null;
  bool get showingSignIn => switch (app.step) {
    AppStep.login || AppStep.code || AppStep.authenticator => true,
    _ => false,
  };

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
    if (ios) {
      return CupertinoPageScaffold(
        backgroundColor: CupertinoTheme.of(context).scaffoldBackgroundColor,
        child: SafeArea(
          top: false,
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              CupertinoSliverNavigationBar(
                leading: showingSignIn ? _wordmark(context) : null,
                largeTitle: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: signedIn
                    ? CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: app.busy ? null : app.logout,
                        child: const Text('Log out'),
                      )
                    : null,
              ),
              SliverToBoxAdapter(child: _content(context)),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: showingSignIn
            ? _wordmark(context)
            : const Text('Einstellen Attendance'),
        actions: [
          if (signedIn)
            IconButton(
              tooltip: 'Log out',
              onPressed: app.busy ? null : app.logout,
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: _content(context),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final padding = ios ? 16.0 : 24.0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Padding(
          padding: EdgeInsets.fromLTRB(padding, 20, padding, 32),
          child: Column(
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
              if (app.session?.account case final PlatformAccount account
                  when account.name.isNotEmpty || account.email.isNotEmpty) ...[
                _identity(context, account),
                const SizedBox(height: 18),
              ],
              ...switch (app.step) {
                AppStep.loading => [
                  if (app.busy)
                    _progress()
                  else
                    _primary('Try again', app.start),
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
      ),
    );
  }

  List<Widget> _login(BuildContext context) => [
    if (!ios) ...[
      _heroIcon(context, Icons.mail_outline_rounded),
      const SizedBox(height: 20),
      Text(title, style: Theme.of(context).textTheme.headlineLarge),
      const SizedBox(height: 8),
    ],
    _description(
      context,
      "Enter your work email. We'll send you a one-time code.",
    ),
    const SizedBox(height: 24),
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
    const SizedBox(height: 20),
    _primary('Continue with email', app.busy ? null : _requestCode),
  ];

  List<Widget> _verify(BuildContext context) {
    final mfa = app.step == AppStep.authenticator;
    return [
      if (!ios) ...[
        _heroIcon(context, Icons.lock_outline_rounded),
        const SizedBox(height: 20),
        Text(title, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 8),
      ],
      _description(
        context,
        mfa
            ? 'Enter the six-digit code from your authenticator app.'
            : 'Enter the six-digit code we sent to ${app.email}.',
      ),
      const SizedBox(height: 24),
      AutofillGroup(
        child: _input(
          context,
          controller: _code,
          label: 'Six-digit code',
          keyboard: TextInputType.number,
          hints: mfa ? const [] : const [AutofillHints.oneTimeCode],
          submit: _verifyCode,
          formatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
        ),
      ),
      const SizedBox(height: 20),
      _primary(mfa ? 'Verify' : 'Sign in', app.busy ? null : _verifyCode),
      if (!mfa) _secondary('Resend code', app.busy ? null : app.resendCode),
      _secondary(
        mfa ? 'Start over' : 'Use a different email',
        app.busy ? null : app.changeEmail,
      ),
    ];
  }

  List<Widget> _companies(BuildContext context) {
    final companies = app.session?.companies ?? const [];
    return [
      if (!ios) ...[
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
      ],
      _description(context, 'Choose a company to open its employee workspace.'),
      const SizedBox(height: 20),
      if (ios)
        CupertinoListSection.insetGrouped(
          margin: EdgeInsets.zero,
          children: [
            for (final company in companies)
              CupertinoListTile.notched(
                leading: const Icon(CupertinoIcons.building_2_fill),
                title: Text(company.name),
                trailing: const CupertinoListTileChevron(),
                onTap: app.busy ? null : () => app.chooseCompany(company.id),
              ),
          ],
        )
      else
        for (final company in companies)
          Card.outlined(
            child: ListTile(
              leading: const Icon(Icons.business_rounded),
              title: Text(company.name),
              trailing: const Icon(Icons.chevron_right),
              onTap: app.busy ? null : () => app.chooseCompany(company.id),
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
    final label = account.name.isEmpty ? account.email : account.name;
    return Row(
      children: [
        Icon(
          ios
              ? CupertinoIcons.person_crop_circle
              : Icons.account_circle_outlined,
          size: 30,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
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
    if (ios) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          CupertinoTextField(
            controller: controller,
            enabled: !app.busy,
            placeholder: keyboard == TextInputType.emailAddress
                ? 'you@company.com'
                : '000000',
            keyboardType: keyboard,
            autofillHints: hints,
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: formatters,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => submit(),
          ),
        ],
      );
    }
    return TextField(
      controller: controller,
      enabled: !app.busy,
      decoration: InputDecoration(
        labelText: label,
        hintText: keyboard == TextInputType.emailAddress
            ? 'you@company.com'
            : null,
        border: const OutlineInputBorder(),
      ),
      keyboardType: keyboard,
      autofillHints: hints,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: formatters,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => submit(),
    );
  }

  Widget _description(BuildContext context, String value) => Text(
    value,
    style: ios
        ? TextStyle(
            color: CupertinoDynamicColor.resolve(
              CupertinoColors.secondaryLabel,
              context,
            ),
            height: 1.35,
          )
        : Theme.of(context).textTheme.bodyLarge,
  );

  Widget _message(BuildContext context, String message) {
    final color = ios
        ? CupertinoDynamicColor.resolve(CupertinoColors.systemRed, context)
        : Theme.of(context).colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(color: color, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _wordmark(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Image.asset(
        'assets/brand/mark.png',
        height: 24,
        excludeFromSemantics: true,
      ),
      const SizedBox(width: 7),
      Text(
        'Einstellen.AI',
        style: ios
            ? CupertinoTheme.of(context).textTheme.navTitleTextStyle
            : Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ],
  );

  Widget _heroIcon(BuildContext context, IconData icon) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: CircleAvatar(
        radius: 27,
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        child: Icon(icon, size: 26),
      ),
    );
  }

  Widget _primary(String label, VoidCallback? action) => SizedBox(
    height: 52,
    child: ios
        ? CupertinoButton.filled(onPressed: action, child: Text(label))
        : FilledButton(onPressed: action, child: Text(label)),
  );

  Widget _secondary(String label, VoidCallback? action) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: EmployeeActionButton(label: label, ios: ios, onPressed: action),
  );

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
