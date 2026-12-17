import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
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
    final row = response is List && response.isNotEmpty ? response.first : response;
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

  factory AccessProfile.fromCache(Map<String, dynamic> row) => AccessProfile(
        userId: row['user_id']?.toString() ?? '',
        email: row['email']?.toString() ?? '',
        systemRole: row['system_role']?.toString() ?? 'user',
        isActive: row['is_active'] == true,
      );

  Map<String, dynamic> toCache() => {
        'user_id': userId,
        'email': email,
        'system_role': systemRole,
        'is_active': isActive,
      };
}

/// Valida acesso e vínculo da conta. Não carrega nem salva permissões de telas.
/// O perfil de autorização mais recente fica no armazenamento local para uso offline.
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
    final profile = AccessProfile.fromRpc(response);
    try {
      await saveCachedAccessProfile(profile);
    } on FileSystemException {
      // A validação online continua válida mesmo se o dispositivo não puder
      // gravar uma cópia local para a próxima sessão offline.
    }
    return profile;
  }

  Future<AccessProfile> activateWithCode(String code) async {
    await _refreshSessionIfNeeded();
    final response = await _client.rpc(
      'activate_employee_link_code',
      params: {'p_code': code},
    );
    final profile = AccessProfile.fromRpc(response);
    try {
      await saveCachedAccessProfile(profile);
    } on FileSystemException {
      // A validação online continua válida mesmo se o dispositivo não puder
      // gravar uma cópia local para a próxima sessão offline.
    }
    return profile;
  }

  Future<void> saveCachedAccessProfile(AccessProfile profile) async {
    final file = await _profileFile(profile.userId);
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(profile.toCache()), flush: true);
  }

  Future<AccessProfile?> loadCachedAccessProfile(String userId) async {
    try {
      final file = await _profileFile(userId);
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final profile = AccessProfile.fromCache(Map<String, dynamic>.from(decoded));
      if (profile.userId != userId || profile.userId.isEmpty) return null;
      return profile;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<File> _profileFile(String userId) async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/authorized_profile_$userId.json');
  }
}
