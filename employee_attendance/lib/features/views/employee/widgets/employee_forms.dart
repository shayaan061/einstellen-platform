part of '../employee_pages.dart';

class _Field {
  const _Field(
    this.key,
    this.label, {
    this.optional = false,
    this.lines = 1,
    this.options = const {},
    this.keyboard,
    this.initial = '',
    this.firstDate,
  });

  final String key;
  final String label;
  final bool optional;
  final int lines;
  final Map<String, String> options;
  final TextInputType? keyboard;
  final String initial;
  final DateTime? firstDate;
}

extension _EmployeeForms on _EmployeeScreenState {
  Future<void> _editContact(Json current) =>
      _editProfileSection('Edit contact details', 'contact', current, const [
        _Field('phone', 'Mobile number', keyboard: TextInputType.phone),
        _Field(
          'personal_email',
          'Personal email',
          keyboard: TextInputType.emailAddress,
          optional: true,
        ),
        _Field('current_address', 'Current address', lines: 3),
        _Field('city', 'City', optional: true),
        _Field('state', 'State', optional: true),
        _Field(
          'pincode',
          'PIN code',
          keyboard: TextInputType.number,
          optional: true,
        ),
        _Field(
          'permanent_address',
          'Permanent address',
          lines: 3,
          optional: true,
        ),
      ]);

  Future<void> _editEmergency(Json current) => _editProfileSection(
    'Edit emergency contact',
    'emergency',
    current,
    const [
      _Field('name', 'Name'),
      _Field('relation', 'Relationship'),
      _Field('phone', 'Phone', keyboard: TextInputType.phone),
    ],
  );

  Future<void> _editProfileSection(
    String title,
    String section,
    Json current,
    List<_Field> fields,
  ) => _form(
    title,
    [
      for (final field in fields)
        _Field(
          field.key,
          field.label,
          keyboard: field.keyboard,
          lines: field.lines,
          optional: field.optional,
          initial: _text(current[field.key]) ?? '',
        ),
    ],
    (values) async {
      await api.employee(
        page.path,
        method: 'PATCH',
        body: {
          'section': section,
          'data': {...current, ...values},
        },
      );
    },
  );

  Future<void> _form(
    String title,
    List<_Field> fields,
    Future<void> Function(Map<String, String>) submit,
  ) async {
    final saved = await Navigator.of(context).push(
      _route<bool>(
        ios,
        (_) => _EmployeeForm(
          ios: ios,
          title: title,
          fields: fields,
          submit: submit,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
    if (saved == true && mounted) _refresh();
  }

  Map<String, String> _options(Object? value) => {
    for (final item in _rows(value)) ?_id(item['id']): ?_text(item['name']),
  };

  Future<void> _newRequest() => _perform(() async {
    final categories = _options(
      await api.employee('hrms/helpdesk/categories/'),
    );
    if (!mounted) return;
    if (categories.isEmpty) {
      throw const PlatformFailure('There are no request categories available.');
    }
    await _form(
      'New request',
      [
        _Field('category_id', 'Category', options: categories),
        const _Field('subject', 'Subject'),
        const _Field('description', 'Description', lines: 4),
        const _Field(
          'priority',
          'Priority',
          options: {
            'low': 'Low',
            'normal': 'Normal',
            'high': 'High',
            'urgent': 'Urgent',
          },
          initial: 'normal',
        ),
      ],
      (values) async {
        await api.employee(page.path, body: values);
      },
    );
  }, reload: false);

  Future<void> _newLeave(Json data) async {
    final types = _options(data['types']);
    if (types.isEmpty) return;
    final today =
        DateTime.tryParse(_text(data['today']) ?? '') ??
        DateUtils.dateOnly(DateTime.now());
    final backdate = (data['backdate_days'] as int? ?? 0).clamp(0, 36500);
    final firstDate = DateTime(today.year, today.month, today.day - backdate);
    final initial = DateFormat('yyyy-MM-dd').format(today);
    await _form(
      'Apply for leave',
      [
        _Field(
          'leave_type_id',
          'Leave type',
          options: types,
          initial: types.length == 1 ? types.keys.single : '',
        ),
        _Field(
          'start_date',
          'Start date',
          firstDate: firstDate,
          initial: initial,
        ),
        _Field('end_date', 'End date', firstDate: firstDate, initial: initial),
        const _Field(
          'start_half',
          'First day',
          options: {'full': 'Full day', 'half': 'Half day'},
          initial: 'full',
        ),
        const _Field(
          'end_half',
          'Last day (multi-day leave)',
          options: {'full': 'Full day', 'half': 'Half day'},
          initial: 'full',
        ),
        const _Field('reason', 'Reason', lines: 3, optional: true),
      ],
      (values) async {
        final start = _parseDate(values['start_date']!);
        final end = _parseDate(values['end_date']!);
        if (end.compareTo(start) < 0) {
          throw const PlatformFailure('The end date is before the start date.');
        }
        await api.employee(
          page.path,
          body: {
            'leave_type_id': values['leave_type_id'],
            'start_date': start,
            'end_date': end,
            'start_half': values['start_half'] == 'half',
            'end_half': start != end && values['end_half'] == 'half',
            'reason': values['reason'],
          },
        );
      },
    );
  }

  String _parseDate(String input) {
    try {
      return DateFormat(
        'yyyy-MM-dd',
      ).format(DateFormat('yyyy-MM-dd').parseStrict(input));
    } on FormatException {
      throw const PlatformFailure('Enter a valid date using YYYY-MM-DD.');
    }
  }

  Future<void> _newAdvance() => _form(
    'Request an advance',
    const [
      _Field(
        'amount',
        'Amount (INR)',
        keyboard: TextInputType.numberWithOptions(decimal: true),
      ),
      _Field(
        'recovery_months',
        'Recovery months (1–24)',
        keyboard: TextInputType.number,
        initial: '1',
      ),
      _Field('reason', 'Reason', lines: 3),
    ],
    (values) async {
      final amount = RegExp(
        r'^([0-9]{1,10})(?:\.([0-9]{1,2}))?$',
      ).firstMatch(values['amount']!);
      final minor = amount == null
          ? 0
          : int.parse(amount[1]!) * 100 +
                int.parse((amount[2] ?? '').padRight(2, '0'));
      final months = int.tryParse(values['recovery_months']!);
      if (minor <= 0) {
        throw const PlatformFailure(
          'Enter a positive amount with up to two decimal places.',
        );
      }
      if (months == null || months < 1 || months > 24) {
        throw const PlatformFailure(
          'Enter a recovery period of 1 to 24 months.',
        );
      }
      await api.employee(
        page.path,
        body: {
          'amount_minor': minor,
          'recovery_months': months,
          'reason': values['reason'],
        },
      );
    },
  );

  Future<void> _reply(_Detail detail) => _form(
    'Add reply',
    const [_Field('body', 'Reply', lines: 4)],
    (values) async {
      await api.employee('${detail.path}comments/', body: values);
    },
  );

  Future<void> _openTextLesson(
    _Detail detail,
    String id,
    String title,
    Json lesson,
    bool done,
  ) async {
    if (done) {
      final content = Text(_text(lesson['body']) ?? '');
      if (ios) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: Text(title),
            content: content,
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      } else {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(child: content),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      }
    } else {
      await _confirm('Mark complete', _text(lesson['body']) ?? title, () async {
        await api.employee('${detail.path}lessons/$id/', body: {'done': true});
      });
    }
  }
}

class _EmployeeForm extends StatefulWidget {
  const _EmployeeForm({
    required this.title,
    required this.ios,
    required this.fields,
    required this.submit,
    required this.onSessionExpired,
  });

  final String title;
  final bool ios;
  final List<_Field> fields;
  final Future<void> Function(Map<String, String>) submit;
  final VoidCallback onSessionExpired;

  @override
  State<_EmployeeForm> createState() => _EmployeeFormState();
}

class _EmployeeFormState extends State<_EmployeeForm> {
  late final _inputs = {
    for (final field in widget.fields)
      if (field.options.isEmpty)
        field.key: TextEditingController(text: field.initial),
  };
  late final _selected = {
    for (final field in widget.fields)
      if (field.options.isNotEmpty) field.key: field.initial,
  };
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in _inputs.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final values = {
      ..._selected,
      for (final field in _inputs.entries) field.key: field.value.text.trim(),
    };
    for (final field in widget.fields) {
      if (!field.optional && values[field.key]!.isEmpty) {
        setState(
          () => _error = 'Enter or choose ${field.label.toLowerCase()}.',
        );
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.submit(values);
      if (mounted) Navigator.of(context).pop(true);
    } on PlatformFailure catch (error) {
      if (!mounted) return;
      if (error.isSessionExpired) {
        widget.onSessionExpired();
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      }
      setState(
        () => _error =
            error.status == null && error.message.contains('connection')
            ? '${error.message} Refresh this page to check whether Platform saved your request before you submit it again.'
            : error.message,
      );
    } on Exception {
      if (mounted) {
        setState(() => _error = 'Could not submit this request. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _choose(_Field field) async {
    final value = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(field.label),
        actions: [
          for (final option in field.options.entries)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, option.key),
              child: Text(option.value),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (value != null && mounted) setState(() => _selected[field.key] = value);
  }

  Future<void> _chooseDate(
    _Field field,
    TextEditingController controller,
  ) async {
    final startDate = DateTime.tryParse(_inputs['start_date']?.text ?? '');
    final first = field.key == 'end_date' && startDate != null
        ? startDate
        : field.firstDate!;
    final last = DateTime(2100, 12, 31);
    final value = DateTime.tryParse(controller.text) ?? first;
    final initial = value.isBefore(first) ? first : value;
    var selected = initial;
    final date = widget.ios
        ? await showCupertinoModalPopup<DateTime>(
            context: context,
            builder: (context) => CupertinoPopupSurface(
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CupertinoButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                        CupertinoButton(
                          onPressed: () => Navigator.pop(context, selected),
                          child: const Text('Done'),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 215,
                      child: CupertinoDatePicker(
                        mode: CupertinoDatePickerMode.date,
                        initialDateTime: initial,
                        minimumDate: first,
                        maximumDate: last,
                        onDateTimeChanged: (value) => selected = value,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : await showDatePicker(
            context: context,
            initialDate: initial,
            firstDate: first,
            lastDate: last,
            helpText: field.label,
          );
    if (date == null || !mounted) return;
    final format = DateFormat('yyyy-MM-dd');
    setState(() {
      controller.text = format.format(date);
      final end = _inputs['end_date'];
      if (field.key == 'start_date' &&
          end != null &&
          (DateTime.tryParse(end.text)?.isBefore(date) ?? true)) {
        end.text = controller.text;
      }
    });
  }

  Widget _input(_Field field) {
    if (field.options.isNotEmpty) {
      if (widget.ios) {
        return _picker(
          field.label,
          field.options[_selected[field.key]] ??
              'Choose ${field.label.toLowerCase()}',
          CupertinoIcons.chevron_down,
          _saving ? null : () => _choose(field),
        );
      }
      return DropdownButtonFormField<String>(
        key: ValueKey(field.key),
        initialValue: _selected[field.key]!.isEmpty
            ? null
            : _selected[field.key],
        decoration: InputDecoration(
          labelText: field.label,
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
        ),
        isExpanded: true,
        items: [
          for (final option in field.options.entries)
            DropdownMenuItem(value: option.key, child: Text(option.value)),
        ],
        onChanged: _saving
            ? null
            : (value) => setState(() => _selected[field.key] = value ?? ''),
      );
    }
    final controller = _inputs[field.key];
    if (field.firstDate != null && controller != null) {
      final value = _date(controller.text) ?? 'Choose date';
      final action = _saving ? null : () => _chooseDate(field, controller);
      return _picker(
        field.label,
        value,
        widget.ios ? CupertinoIcons.calendar : Icons.calendar_today_outlined,
        action,
      );
    }
    if (widget.ios) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(field.label),
          const SizedBox(height: 6),
          CupertinoTextField(
            controller: controller,
            enabled: !_saving,
            keyboardType: field.keyboard,
            maxLines: field.lines,
            padding: const EdgeInsets.all(12),
          ),
        ],
      );
    }
    return TextField(
      controller: controller,
      enabled: !_saving,
      keyboardType: field.keyboard,
      maxLines: field.lines,
      decoration: InputDecoration(labelText: field.label),
    );
  }

  Widget _picker(
    String label,
    String value,
    IconData icon,
    VoidCallback? action,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 6),
      EmployeeActionButton(
        label: value,
        ios: widget.ios,
        icon: icon,
        onPressed: action,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final field in widget.fields) ...[
                  _input(field),
                  const SizedBox(height: 12),
                ],
                if (_error case final error?) ...[
                  Text(error),
                  const SizedBox(height: 12),
                ],
                EmployeeActionButton(
                  label: _saving ? 'Submitting…' : 'Submit',
                  ios: widget.ios,
                  onPressed: _saving ? null : _save,
                  style: EmployeeActionStyle.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return PopScope(
      canPop: !_saving,
      child: widget.ios
          ? CupertinoPageScaffold(
              navigationBar: CupertinoNavigationBar(middle: Text(widget.title)),
              child: content,
            )
          : Scaffold(
              appBar: AppBar(title: Text(widget.title)),
              body: content,
            ),
    );
  }
}
