import 'package:employee_attendance/core/network/json.dart';

class Company {
  const Company(this.id, this.name);

  final String id;
  final String name;
}

class PlatformAccount {
  PlatformAccount(Json data)
    : email = (data['email'] as String? ?? '').trim(),
      name = [data['first_name'], data['last_name']]
          .whereType<String>()
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .join(' ');

  final String email;
  final String name;
}

class PlatformSession {
  PlatformSession(Json data)
    : account = PlatformAccount(data['account'] as Json? ?? const {}),
      companies = [
        for (final item in data['tenants'] as List)
          Company(item['id'] as String, item['name'] as String),
      ],
      activeId = (data['active'] as Json?)?['tenant_id'] as String?,
      _scope = data['active'] as Json? ?? const {};

  final PlatformAccount account;
  final List<Company> companies;
  final String? activeId;
  final Json _scope;

  bool permits(String module, {String? feature}) =>
      (_scope['modules'] as List?)?.contains(module) == true &&
      (_scope['permissions'] as List?)?.contains('$module.self_service') ==
          true &&
      (_scope['features_off'] as List?)?.contains(feature) != true;

  bool get canAttend =>
      !_scope.containsKey('permissions') ||
      permits('hrms', feature: 'hrms.attendance');

  Company? get active =>
      companies.where((item) => item.id == activeId).firstOrNull;
}
