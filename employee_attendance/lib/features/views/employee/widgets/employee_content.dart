part of '../employee_pages.dart';

Json _map(Object? value) => value is Json ? value : const {};
Iterable<Json> _rows(Object? value) =>
    value is List ? value.whereType<Json>() : const [];
String? _text(Object? value) => switch (value) {
  String s when s.trim().isNotEmpty => s,
  num n => n.toString(),
  _ => null,
};

String? _id(Object? value) {
  final id = _text(value);
  return id != null &&
          RegExp(
            r'^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
            caseSensitive: false,
          ).hasMatch(id)
      ? id
      : null;
}

String? _status(Object? value) {
  final text = _text(value)?.replaceAll('_', ' ');
  return text == null ? null : '${text[0].toUpperCase()}${text.substring(1)}';
}

String? _date(Object? value) {
  final text = _text(value);
  final parsed = text == null ? null : DateTime.tryParse(text);
  return parsed == null ? text : DateFormat.yMMMd().format(parsed.toLocal());
}

String? _money(Object? value, [Object? currency]) {
  final minor = value is num ? value : num.tryParse(_text(value) ?? '');
  if (minor == null) return null;
  final code = _text(currency) ?? 'INR';
  return NumberFormat.simpleCurrency(
    name: code,
    locale: 'en_IN',
  ).format(minor / 100);
}

String? _join(Iterable<Object?> parts) {
  final text = parts.map(_text).whereType<String>().join(' · ');
  return text.isEmpty ? null : text;
}

extension _EmployeeContent on _EmployeeScreenState {
  Widget _list(
    String title,
    Object? source,
    Widget Function(Json) row, {
    String empty = 'No records yet.',
  }) {
    final rows = _rows(source).map(row).toList();
    return _section(title, rows.isEmpty ? [_tile(empty)] : rows);
  }

  Widget _fields(
    String title,
    Map<String, Object?> fields, {
    String empty = 'No details available.',
  }) {
    final rows = [
      for (final entry in fields.entries)
        if (_text(entry.value) case final value?)
          _tile(entry.key, subtitle: value),
    ];
    return _section(title, rows.isEmpty ? [_tile(empty)] : rows);
  }

  Widget _balance(Json row) => _tile(
    _text(_map(row['type'])['name'] ?? row['name']) ?? 'Leave balance',
    subtitle: _text(row['remaining'] ?? row['available'] ?? row['balance']),
  );

  VoidCallback? _cancel(Json row, String path, Set<String> statuses) {
    final id = _id(row['id']);
    if (_working || id == null || !statuses.contains(row['status'])) {
      return null;
    }
    return () => _confirm(
      'Cancel request',
      'Cancel this request in Platform?',
      () async {
        await api.employee('$path$id/cancel/', body: {});
      },
    );
  }

  Widget _person(Json row, {String? manager}) => _tile(
    _text(row['name']) ?? 'Employee',
    subtitle: _join([
      row['job_title'],
      row['department'],
      row['work_email'] ?? row['email'],
      if (manager != null) 'Reports to $manager',
    ]),
  );

  List<Widget> _content(Object? data) {
    final row = _map(data);
    final detail = widget._detail;
    if (detail != null) return _detailContent(detail, row);
    final records = data is List ? data : const [];
    switch (page) {
      case EmployeePage.home:
        final me = _map(row['me']);
        final now = _map(row['now']);
        final pending = _map(row['my_open']);
        return [
          _section('My workspace', [_person(me)]),
          _fields('Today', {
            'Date': _date(row['today']),
            if (now['checked_in'] case final bool checkedIn)
              'Attendance': checkedIn ? 'Checked in' : 'Checked out',
          }),
          if (pending.isNotEmpty)
            _fields('Pending requests', {
              'Time off': pending['leave'],
              'Attendance corrections': pending['corrections'],
              'Help desk': pending['tickets'],
            }),
          if (_rows(row['balances']).isNotEmpty)
            _list('Time off balances', row['balances'], _balance),
          if (_rows(row['holidays']).isNotEmpty)
            _list('Upcoming holidays', row['holidays'], _holiday),
        ];
      case EmployeePage.profile:
        final details = _map(row['details']);
        final personal = _map(details['personal']);
        final contact = _map(details['contact']);
        final emergency = _map(details['emergency']);
        return [
          _fields('Employment', {
            'Name': row['name'],
            'Employee code': row['employee_code'],
            'Job title': row['job_title'],
            'Department': row['department'],
            'Work email': row['work_email'],
            'Joining date': _date(row['joining_date']),
            'Manager': _map(row['manager'])['name'],
            'Employment type': _status(row['employment_type']),
          }),
          if (personal.isNotEmpty)
            _fields('Personal', {
              'Date of birth': _date(personal['dob']),
              'Gender': _status(personal['gender']),
              'Blood group': personal['blood_group'],
              'Nationality': personal['nationality'],
            }),
          if (contact.isNotEmpty)
            _fields('Contact', {
              'Personal email': contact['personal_email'],
              'Phone': contact['phone'],
              'Current address': _join([
                contact['current_address'],
                contact['city'],
                contact['state'],
                contact['pincode'],
              ]),
              'Permanent address': contact['permanent_address'],
            }),
          _button('Edit contact details', () => _editContact(contact)),
          if (emergency.isNotEmpty)
            _fields('Emergency contact', {
              'Name': emergency['name'],
              'Relationship': emergency['relation'],
              'Phone': emergency['phone'],
            }),
          _button('Edit emergency contact', () => _editEmergency(emergency)),
          _list('Documents', row['documents'], (doc) {
            final id = _id(doc['id']);
            final name = _text(doc['label'] ?? doc['filename']) ?? 'Document';
            final filename = _text(doc['filename']) ?? '';
            if (id != null && filename.toLowerCase().endsWith('.pdf')) {
              return _pdfButton(
                name,
                'hrms/me/documents/$id/file/',
                'employee-document.pdf',
              );
            }
            return _tile(
              name,
              subtitle: _join([filename, _status(doc['status'])]),
            );
          }),
        ];
      case EmployeePage.assets:
        return [
          _list('Assigned to me', data, (asset) {
            final id = _id(asset['id']);
            return _tile(
              _text(asset['name']) ?? 'Asset',
              subtitle: _join([
                asset['tag'],
                _status(asset['status']),
                if (asset['acknowledged_at'] == null)
                  'Awaiting receipt confirmation'
                else
                  'Receipt confirmed',
              ]),
              onTap: id == null || _working || asset['acknowledged_at'] != null
                  ? null
                  : () => _confirm(
                      'Confirm receipt',
                      'Confirm that you received this asset?',
                      () async {
                        await api.employee(page.path, body: {'asset_id': id});
                      },
                    ),
            );
          }),
        ];
      case EmployeePage.corrections:
        final month = AttendanceMonth(row);
        final today = month.today;
        final missed = month.days.values
            .where((day) => day.status == 'missed_punch')
            .toList()
            .reversed
            .take(3);
        return [
          _button(
            'Choose a day on the calendar',
            () => _chooseCorrectionDay(today),
          ),
          if (missed.isNotEmpty)
            _section('Recent missed checkouts', [
              for (final day in missed)
                _tile(
                  DateFormat.yMMMMd().format(day.date),
                  subtitle: day.firstIn == null
                      ? null
                      : 'Checked in at ${day.firstIn}',
                  onTap: () => _chooseCorrectionDay(day.date),
                ),
            ]),
          _list(
            'Requested corrections',
            row['corrections'],
            (item) => _tile(
              _date(item['date']) ?? 'Correction',
              subtitle: _join([
                _status(item['status']),
                item['in_time'],
                item['out_time'],
                item['reason'],
              ]),
              onTap: _cancel(item, 'hrms/me/attendance/corrections/', {
                'pending',
              }),
            ),
          ),
        ];
      case EmployeePage.leave:
        return _leaveContent(row);
      case EmployeePage.requests:
        return [
          _button('New request', _newRequest, primary: true),
          _list('My tickets', data, (item) {
            final id = _id(item['id']);
            final title = _text(item['subject']) ?? 'Request';
            return _tile(
              title,
              subtitle: _join([
                item['number'],
                _status(item['status']),
                _date(item['created_at']),
              ]),
              onTap: id == null
                  ? null
                  : () => _open(
                      _Detail(
                        _DetailKind.request,
                        title,
                        'hrms/helpdesk/tickets/$id/',
                        page.web,
                      ),
                    ),
            );
          }),
        ];
      case EmployeePage.learning:
        return [
          _list(
            'My courses',
            [
              for (final assignment in _rows(row['assignments']))
                ..._rows(assignment['courses']),
            ],
            (item) {
              final id = _id(item['id']);
              final title = _text(item['title']) ?? 'Course';
              return _tile(
                title,
                subtitle: _join([
                  item['category'],
                  item['completed'] == true
                      ? 'Completed'
                      : _status(item['status']),
                ]),
                onTap: id == null
                    ? null
                    : () => _open(
                        _Detail(
                          _DetailKind.course,
                          title,
                          '${page.path}courses/$id/',
                          '${page.web}/$id',
                        ),
                      ),
              );
            },
          ),
          if (_rows(row['assignments']).isNotEmpty)
            _list(
              'Assignments',
              row['assignments'],
              (item) => _tile(
                _text(item['title']) ?? 'Learning path',
                subtitle: _text(item['description']),
              ),
            ),
          if (_rows(row['certificates']).isNotEmpty)
            _list('Certificates', row['certificates'], (item) {
              final id = _id(item['id']);
              final title = _text(item['title']) ?? 'Certificate';
              return id == null
                  ? _tile(title)
                  : _pdfButton(
                      title,
                      '${page.path}certificates/$id.pdf',
                      'course-certificate.pdf',
                    );
            }),
        ];
      case EmployeePage.exit:
        final separation = _map(row['separation'] ?? row['last_closed']);
        return [
          _fields('Exit status', {
            'Status': separation.isEmpty
                ? 'No exit record'
                : _status(separation['status']),
            'Reason': _status(separation['reason']),
            'Notice period (days)': row['notice_days'],
            'Last working day': _date(separation['last_working_day']),
          }),
          if (separation.isNotEmpty)
            _list(
              'Exit tasks',
              separation['tasks'],
              (item) => _exitTask(separation, item),
            ),
        ];
      case EmployeePage.directory:
        return [
          _list('Employees', data, _person, empty: 'No employees found.'),
        ];
      case EmployeePage.org:
        final names = {
          for (final person in _rows(data))
            _id(person['id']): _text(person['name']),
        }..remove(null);
        return [
          _list(
            'Reporting lines',
            data,
            (person) =>
                _person(person, manager: names[_id(person['manager_id'])]),
          ),
        ];
      case EmployeePage.approvals:
        return [
          _list(
            'Waiting for my decision',
            records.firstOrNull,
            _approval,
            empty: 'No approvals waiting for you.',
          ),
          _list(
            'Sent by me',
            records.lastOrNull,
            _approval,
            empty: 'No requests awaiting approval.',
          ),
        ];
      case EmployeePage.salary:
        final current = _map(row['salary']);
        return [
          _fields('Current salary', {
            'Annual CTC': _money(
              current['annual_ctc_minor'],
              current['currency'],
            ),
            'Monthly gross': _money(
              current['monthly_gross_minor'],
              current['currency'],
            ),
            'Effective from': _date(current['effective_from']),
          }, empty: 'No salary is on file.'),
          if (current.isNotEmpty)
            _list(
              'Monthly breakdown',
              current['breakup'],
              (item) => _tile(
                _text(item['name']) ?? 'Component',
                subtitle: _money(item['monthly_minor'], current['currency']),
              ),
            ),
          _list(
            'Salary revisions',
            row['history'],
            (item) => _tile(
              _date(item['effective_from']) ?? 'Revision',
              subtitle: _join([
                _money(item['annual_ctc_minor'], item['currency']),
                if (item['upcoming'] == true) 'Upcoming',
              ]),
            ),
          ),
        ];
      case EmployeePage.payslips:
        return [
          _list(
            'Published payslips',
            records.firstOrNull,
            (item) => _payslip(item, false),
          ),
          _list(
            'Historical payslips',
            _map(records.lastOrNull)['payslips'],
            (item) => _payslip(item, true),
          ),
        ];
      case EmployeePage.tax:
        final declaration = _map(records.firstOrNull);
        final projection = _map(records.lastOrNull);
        final summary = _map(projection['summary']);
        return [
          _fields('Tax declaration', {
            'Financial year': declaration['fy'],
            'Regime': _status(declaration['regime']),
            'Status': _status(declaration['status']),
          }),
          if (summary.isNotEmpty)
            _fields('Platform estimate', {
              'Annual tax': _money(summary['annual_tax_minor']),
              'Tax deducted so far': _money(summary['tds_deducted_minor']),
              'Remaining tax': _money(summary['remaining_minor']),
            }),
          _pdfButton(
            'Share tax computation PDF',
            'payroll/me/tax-projection/',
            'income-tax-computation.pdf',
            query: const {'output': 'pdf'},
          ),
          if (_rows(declaration['proofs']).isNotEmpty)
            _list(
              'Submitted proofs',
              declaration['proofs'],
              (item) => _tile(
                _text(item['filename']) ?? 'Proof',
                subtitle: _status(item['status']),
              ),
            ),
        ];
      case EmployeePage.form16:
        final current = _map(records.firstOrNull);
        return [
          _fields('Form 16 Part B', {
            'Financial year': current['fy'],
            'Assessment year': current['assessment_year'],
            'Tax deducted': _money(current['tds_total_minor']),
          }),
          _pdfButton(
            'Share Form 16 PDF',
            page.path,
            'form-16.pdf',
            query: {'output': 'pdf', 'fy': ?_text(current['fy'])},
          ),
          _list('Archived forms', _map(records.lastOrNull)['form16'], (item) {
            final id = _id(item['id']);
            final title = _text(item['filename']) ?? 'Form 16';
            return id == null
                ? _tile(title, subtitle: _text(item['fy']))
                : _pdfButton(
                    title,
                    'payroll/me/history/files/$id/',
                    'archived-form-16.pdf',
                  );
          }),
        ];
      case EmployeePage.expenses:
        return [
          _list('Claims', data, (item) {
            final id = _id(item['id']);
            final title = _text(item['title']) ?? 'Expense claim';
            return _tile(
              title,
              subtitle: _join([
                item['number'],
                _status(item['status']),
                _money(item['total_minor'], item['currency']),
              ]),
              onTap: id == null
                  ? null
                  : () => _open(
                      _Detail(
                        _DetailKind.claim,
                        title,
                        '${page.path}$id/',
                        '${page.web}/$id',
                      ),
                    ),
            );
          }),
        ];
      case EmployeePage.advances:
        return [
          _button('Request an advance', _newAdvance, primary: true),
          _list(
            'My advances',
            data,
            (item) => _tile(
              _text(item['number']) ?? 'Advance',
              subtitle: _join([
                _money(item['amount_minor'], item['currency']),
                _status(item['status']),
                item['reason'],
                if ((item['status'] == 'paid'
                        ? _money(item['outstanding_minor'], item['currency'])
                        : null)
                    case final balance?)
                  '$balance outstanding',
              ]),
              onTap: _cancel(item, page.path, {'requested'}),
            ),
          ),
        ];
      case EmployeePage.security:
        final mfa = _map(row['mfa']);
        return [
          _fields('Two-step verification', {
            'Status': mfa['enabled'] == true ? 'On' : 'Off',
            'Required by company': row['mfa_required'] == true ? 'Yes' : 'No',
            if (mfa['enabled'] == true)
              'Recovery codes left': mfa['recovery_codes_left'],
          }),
          _list('Active sessions', row['sessions'], (item) {
            final id = _id(item['id']);
            final current = item['current'] == true;
            return _tile(
              current ? 'This device' : 'Other session',
              subtitle: _join([
                item['user_agent'],
                _date(item['last_seen_at']),
              ]),
              onTap: current || id == null || _working
                  ? null
                  : () => _confirm(
                      'Sign out session',
                      'Sign out this other device?',
                      () async {
                        await api.employee(
                          'me/security/sessions/$id/',
                          method: 'DELETE',
                        );
                      },
                    ),
            );
          }),
        ];
    }
  }

  Widget _holiday(Json item) =>
      _tile(_text(item['name']) ?? 'Holiday', subtitle: _date(item['date']));

  Widget _approval(Json item) => _tile(
    _text(item['title']) ?? 'Approval',
    subtitle: _join([
      item['label'],
      item['requested_by_name'],
      item['step_label'],
      _date(item['created_at']),
    ]),
  );

  Widget _exitTask(Json separation, Json task) {
    final id = _id(task['id']);
    final done = task['done_at'] != null;
    final title = _text(task['title']) ?? 'Task';
    final action = done ? 'Reopen task' : 'Complete task';
    final canUpdate =
        !_working &&
        id != null &&
        task['auto'] == '' &&
        const {'pending', 'approved', 'exited'}.contains(separation['status']);
    return _tile(
      title,
      subtitle: _join([done ? 'Done' : 'Open', task['note']]),
      onTap: canUpdate
          ? () => _confirm(action, title, () async {
              await api.employee(
                '${page.path}tasks/$id/',
                body: {'done': !done, 'note': task['note'] ?? ''},
              );
            })
          : null,
    );
  }

  Widget _payslip(Json item, bool historical) {
    final id = _id(item[historical ? 'id' : 'line_id']);
    final title = _text(item['label'] ?? item['month']) ?? 'Payslip';
    final subpath = historical ? 'history/' : '';
    final path = historical ? 'payroll/me/history/payslips/' : page.path;
    return _tile(
      title,
      subtitle: _money(item['net_minor'], item['currency']),
      onTap: id == null
          ? null
          : () => _open(
              _Detail(
                _DetailKind.payslip,
                title,
                '$path$id/',
                '${page.web}/$subpath$id',
              ),
            ),
    );
  }

  List<Widget> _detailContent(_Detail detail, Json row) =>
      switch (detail.kind) {
        _DetailKind.course => [
          _fields('Course', {
            'Description': row['description'],
            'Estimated minutes': row['estimated_minutes'],
            'Status': row['completed'] == true ? 'Completed' : 'In progress',
          }),
          _list('Lessons', row['lessons'], (lesson) {
            final id = _id(lesson['id']);
            final done = lesson['done'] == true;
            final title = _text(lesson['title']) ?? 'Lesson';
            return _tile(
              title,
              subtitle: _join([
                _status(lesson['kind']),
                done ? 'Completed' : null,
                lesson['minutes'],
              ]),
              onTap: id == null || lesson['kind'] != 'text' || _working
                  ? null
                  : () => _openTextLesson(detail, id, title, lesson, done),
            );
          }),
          if (_map(row['quiz']).isNotEmpty)
            _fields('Quiz', {
              'Questions': _map(row['quiz'])['questions'],
              'Status': _map(row['quiz'])['passed'] == true
                  ? 'Passed'
                  : 'Open in Platform to take the quiz',
            }),
        ],
        _DetailKind.request => [
          _fields('Request', {
            'Status': _status(row['status']),
            'Priority': _status(row['priority']),
            'Description': row['description'],
            'Opened': _date(row['created_at']),
          }),
          _list(
            'Conversation',
            row['comments'],
            (item) => _tile(
              _text(item['author_name'] ?? item['author']) ?? 'Reply',
              subtitle: _text(item['body'] ?? item['message']),
            ),
          ),
          _button('Add reply', () => _reply(detail)),
        ],
        _DetailKind.payslip => [
          _fields('Pay summary', {
            'Period': row['label'],
            'Gross pay': _money(row['gross_minor'], row['currency']),
            'Deductions': _money(row['deductions_minor'], row['currency']),
            'Net pay': _money(row['net_minor'], row['currency']),
          }),
          if (row['has_data'] != false || row['has_pdf'] == true)
            _pdfButton(
              'Share payslip PDF',
              detail.path,
              'payslip.pdf',
              query: const {'output': 'pdf'},
            ),
          if (_rows(row['earnings']).isNotEmpty)
            _list(
              'Earnings',
              row['earnings'],
              (item) => _tile(
                _text(item['name']) ?? 'Earning',
                subtitle: _money(item['amount_minor'], row['currency']),
              ),
            ),
          if (_rows(row['deductions']).isNotEmpty)
            _list(
              'Deductions',
              row['deductions'],
              (item) => _tile(
                _text(item['name']) ?? 'Deduction',
                subtitle: _money(item['amount_minor'], row['currency']),
              ),
            ),
        ],
        _DetailKind.claim => [
          _fields('Claim', {
            'Number': row['number'],
            'Status': _status(row['status']),
            'Total': _money(row['total_minor'], row['currency']),
            'Decision note': row['decision_note'],
          }),
          _list(
            'Items',
            row['items'],
            (item) => _tile(
              _text(item['description'] ?? item['category']) ?? 'Expense',
              subtitle: _join([
                item['category'],
                _date(item['date']),
                _money(item['amount_minor'], row['currency']),
              ]),
            ),
          ),
          if (row['status'] == 'draft')
            _button(
              'Submit claim',
              () => _confirm(
                'Submit claim',
                'Send this draft claim for approval?',
                () async {
                  await api.employee('${detail.path}submit/', body: {});
                },
              ),
            ),
        ],
      };
}
