import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/config/app_version_config.dart';

class AppVersionPolicy {
  final int minimumBuild;
  final DateTime updatedAt;

  const AppVersionPolicy({
    required this.minimumBuild,
    required this.updatedAt,
  });

  factory AppVersionPolicy.fromRow(Map<String, dynamic> row) {
    final minimumBuild = int.tryParse(row['minimum_build']?.toString() ?? '');
    final updatedAt = DateTime.tryParse(row['updated_at']?.toString() ?? '');
    if (minimumBuild == null || minimumBuild < 1 || updatedAt == null) {
      throw const FormatException('Política de versão inválida.');
    }
    return AppVersionPolicy(minimumBuild: minimumBuild, updatedAt: updatedAt);
  }

  factory AppVersionPolicy.fromJson(Map<String, dynamic> json) =>
      AppVersionPolicy.fromRow(json);

  Map<String, dynamic> toJson() => {
        'minimum_build': minimumBuild,
        'updated_at': updatedAt.toIso8601String(),
      };
}

class AppVersionCheck {
  final int installedBuild;
  final AppVersionPolicy policy;
  final bool usedCachedPolicy;
  final bool usedFallback;

  const AppVersionCheck({
    required this.installedBuild,
    required this.policy,
    required this.usedCachedPolicy,
    required this.usedFallback,
  });

  bool get isOutdated => installedBuild < policy.minimumBuild;
}

/// Consulta o Supabase quando possível e usa a última política salva offline.
/// Se nunca houve consulta, usa o mínimo embutido no app para permitir o
/// primeiro uso sem conexão.
class AppVersionRepository {
  static const _cacheFileName = 'app_release_control.json';
  static const _requestTimeout = Duration(seconds: 5);

  final SupabaseClient _client;

  AppVersionRepository([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  Future<AppVersionCheck> check() async {
    final installedBuild = AppVersionConfig.installedBuild;

    try {
      final row = await _client
          .from(AppVersionConfig.controlTable)
          .select('minimum_build, updated_at')
          .maybeSingle()
          .timeout(_requestTimeout);

      if (row != null) {
        final policy = AppVersionPolicy.fromRow(row);
        await _saveCachedPolicy(policy);
        return AppVersionCheck(
          installedBuild: installedBuild,
          policy: policy,
          usedCachedPolicy: false,
          usedFallback: false,
        );
      }
    } catch (_) {
      // Indisponibilidade, tabela ainda não criada ou dados inválidos:
      // tenta a política local antes de recorrer ao fallback embutido.
    }

    final cachedPolicy = await _loadCachedPolicy();
    if (cachedPolicy != null) {
      return AppVersionCheck(
        installedBuild: installedBuild,
        policy: cachedPolicy,
        usedCachedPolicy: true,
        usedFallback: false,
      );
    }

    return AppVersionCheck(
      installedBuild: installedBuild,
      policy: AppVersionPolicy(
        minimumBuild: AppVersionConfig.fallbackMinimumBuild,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      ),
      usedCachedPolicy: false,
      usedFallback: true,
    );
  }

  Future<void> _saveCachedPolicy(AppVersionPolicy policy) async {
    try {
      final file = await _cacheFile();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(policy.toJson()), flush: true);
    } catch (_) {
      // A política remota continua válida mesmo se não puder salvar o cache.
    }
  }

  Future<AppVersionPolicy?> _loadCachedPolicy() async {
    try {
      final file = await _cacheFile();
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      return AppVersionPolicy.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  Future<File> _cacheFile() async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/$_cacheFileName');
  }
}
