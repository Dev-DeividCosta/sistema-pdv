import 'dart:developer' as developer;

import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// Conecta o banco SQLite local ao PowerSync usando a sessão atual do Supabase.
///
/// O download usa o JWT do usuário autenticado. As alterações feitas no banco
/// local são enviadas ao Supabase pela API PostgREST e continuam protegidas
/// pelas permissões e políticas RLS do usuário.
class SupabaseConnector extends PowerSyncBackendConnector {
  SupabaseClient get _supabase => Supabase.instance.client;

  @override
  Future<PowerSyncCredentials?> fetchCredentials() async {
    final session = _supabase.auth.currentSession;
    if (session == null) return null;

    return PowerSyncCredentials(
      endpoint: SupabaseConfig.powerSyncUrl,
      token: session.accessToken,
      userId: session.user.id,
    );
  }

  @override
  void invalidateCredentials() {
    // O Supabase Auth renova o token automaticamente quando possível.
    // Na próxima tentativa, fetchCredentials() lê a sessão atualizada.
  }

  @override
  Future<void> uploadData(PowerSyncDatabase database) async {
    final transaction = await database.getNextCrudTransaction();
    if (transaction == null) return;

    CrudEntry? lastOperation;

    try {
      for (final operation in transaction.crud) {
        lastOperation = operation;
        final table = _supabase.rest.from(operation.table);

        switch (operation.op) {
          case UpdateType.put:
            final data = <String, dynamic>{
              ..._normalizeDateFields(operation.opData),
              'id': operation.id,
            };
            await table.upsert(data);
            break;

          case UpdateType.patch:
            await table
                .update(_normalizeDateFields(operation.opData))
                .eq('id', operation.id);
            break;

          case UpdateType.delete:
            await table.delete().eq('id', operation.id);
            break;
        }
      }

      await transaction.complete();
    } on PostgrestException catch (error, stackTrace) {
      developer.log(
        'Erro ao enviar alteração do PowerSync para ${lastOperation?.table}.',
        name: 'supabase_connector',
        error: error,
        stackTrace: stackTrace,
      );

      // Erros de dados, integridade ou permissão não serão corrigidos por uma
      // nova tentativa. A transação é removida para não bloquear a fila.
      final code = error.code;
      final isFatal = code != null && _isFatalResponseCode(code);
      if (isFatal) {
        await transaction.complete();
        return;
      }

      // Erros de rede ou indisponibilidade temporária mantêm a transação na
      // fila. O PowerSync tentará enviá-la novamente.
      rethrow;
    }
  }

  static bool _isFatalResponseCode(String code) {
    return RegExp(r'^22').hasMatch(code) ||
        RegExp(r'^23').hasMatch(code) ||
        code == '42501';
  }

  /// O Drift/PowerSync pode serializar DateTime como Unix timestamp em
  /// segundos. O PostgreSQL espera uma data no formato ISO 8601 para colunas
  /// timestamp/timestamptz. Mantém strings ISO já prontas sem modificá-las.
  static Map<String, dynamic> _normalizeDateFields(
    Map<String, dynamic>? source,
  ) {
    final data = <String, dynamic>{...?source};

    for (final field in const ['created_at', 'updated_at']) {
      final value = data[field];
      if (value is num) {
        data[field] = DateTime.fromMillisecondsSinceEpoch(
          (value * 1000).round(),
          isUtc: true,
        ).toIso8601String();
      } else if (value is String) {
        final seconds = num.tryParse(value);
        if (seconds != null) {
          data[field] = DateTime.fromMillisecondsSinceEpoch(
            (seconds * 1000).round(),
            isUtc: true,
          ).toIso8601String();
        }
      }
    }

    return data;
  }
}
