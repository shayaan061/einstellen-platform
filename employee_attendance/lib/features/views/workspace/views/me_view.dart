part of '../employee_workspace.dart';

extension _WorkspaceAccount on _EmployeeWorkspaceState {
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
}
