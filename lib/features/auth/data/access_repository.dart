import 'package:supabase_flutter/supabase_flutter.dart';

class AccessProfile {
  final String userId;
  final String email;
  final String systemRole;
  final bool isActive;

  const AccessProfile({
    required this.userId,
    required this.email,
    required this.systemRole,
    required this.isActive,
  });

  bool get isAdmin => systemRole == 'admin' || systemRole == 'manager';

  factory AccessProfile.fromRpc(Object? response) {
    final row = response is List && response.isNotEmpty
        ? response.first
        : response;
    if (row is! Map) {
      throw const FormatException('Resposta de autorização inválida.');
    }

    return AccessProfile(
      userId: row['user_id']?.toString() ?? '',
      email: row['email']?.toString() ?? '',
      systemRole: row['system_role']?.toString() ?? 'user',
      isActive: row['is_active'] == true || row['is_active'] == 1,
    );
  }
}

class AccessRepository {
  final SupabaseClient _client;

  AccessRepository([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  Future<void> _refreshSessionIfNeeded() async {
    final session = _client.auth.currentSession;
    if (session == null || !session.isExpired) return;
    await _client.auth.refreshSession();
  }

  Future<AccessProfile?> ensureCurrentUserAccess() async {
    await _refreshSessionIfNeeded();
    final response = await _client.rpc('ensure_current_user_access');
    if (response is List && response.isEmpty) return null;
    if (response == null) return null;
    return AccessProfile.fromRpc(response);
  }

  Future<AccessProfile> activateWithCode(String code) async {
    await _refreshSessionIfNeeded();
    final response = await _client.rpc(
      'activate_employee_link_code',
      params: {'p_code': code},
    );
    return AccessProfile.fromRpc(response);
  }
}
