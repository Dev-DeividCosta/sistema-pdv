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
    var session = _supabase.auth.currentSession;
    if (session == null) return null;

    if (session.isExpired) {
      final refreshed = await _supabase.auth.refreshSession();
      session = refreshed.session;
    }

    if (session == null || session.isExpired) return null;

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
              ..._normalizeUploadData(operation.table, operation.opData),
              'id': operation.id,
            };
            await table.upsert(data);
            break;

          case UpdateType.patch:
            await table
                .update(_normalizeUploadData(operation.table, operation.opData))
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

    for (final field in const [
      'created_at',
      'updated_at',
      'sold_at',
      'paid_at',
      'voucher_date',
    ]) {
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

  /// Supabase armazena as flags de customers como boolean, enquanto o schema
  /// local PowerSync/SQLite expõe essas colunas como 0/1.
  static Map<String, dynamic> _normalizeUploadData(
    String tableName,
    Map<String, dynamic>? source,
  ) {
    final data = _normalizeDateFields(source);
    if (tableName == 'customers') {
      // Operações já enfileiradas pela versão anterior podem ainda conter
      // chaves portuguesas. Converte-as antes de enviar o JSON ao PostgREST.
      const legacyFieldNames = {
        'nome': 'name',
        'apelido': 'nickname',
        'cpf': 'tax_id',
        'rua': 'address',
        'numero': 'address_number',
        'complemento': 'address_complement',
        'bairro': 'neighborhood',
        'uf': 'state_code',
        'cep': 'postal_code',
        'telefone_fixo': 'landline_phone',
        'celular': 'mobile_phone',
        'observacoes': 'notes',
        'is_ativo': 'is_active',
      };
      for (final entry in legacyFieldNames.entries) {
        if (data.containsKey(entry.key)) {
          data.putIfAbsent(entry.value, () => data[entry.key]);
          data.remove(entry.key);
        }
      }

      for (final field in const ['is_active', 'is_deleted']) {
        if (data.containsKey(field)) {
          data[field] = _asBoolean(data[field]);
        }
      }
    }
    return data;
  }

  static Object? _asBoolean(Object? value) {
    if (value == null || value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      switch (value.trim().toLowerCase()) {
        case '1':
        case 'true':
        case 't':
        case 'yes':
        case 'y':
        case 'on':
          return true;
        case '0':
        case 'false':
        case 'f':
        case 'no':
        case 'n':
        case 'off':
          return false;
      }
    }
    return value;
  }
}
