import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';

import '../../../../app/database/app_database.dart';
import '../models/payment_method_model.dart';

class PaymentMethodLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase _powerSyncDb;

  PaymentMethodLocalDataSource(this._db, this._powerSyncDb);

  Stream<List<PaymentMethodModel>> watchPaymentMethods() {
    return _powerSyncDb
        .watch(
          '''
          SELECT id, name, is_active, is_deleted, created_at
          FROM payment_methods
          WHERE is_deleted = 0
          ORDER BY lower(name)
          ''',
        )
        .map(
          (rows) => rows
              .map(
                (row) => PaymentMethodModel(
                  id: row['id'] as String,
                  name: row['name'] as String,
                  isActive: (row['is_active'] as num? ?? 1) != 0,
                  createdAt: _parseDate(row['created_at']),
                ),
              )
              .toList(growable: false),
        );
  }

  Future<void> savePaymentMethod(PaymentMethodModel paymentMethod) async {
    await _db.customInsert(
      '''
      INSERT OR REPLACE INTO payment_methods
        (id, name, is_active, is_deleted, created_at)
      VALUES (?, ?, ?, 0, ?)
      ''',
      variables: [
        Variable<String>(paymentMethod.id),
        Variable<String>(paymentMethod.name),
        Variable<int>(paymentMethod.isActive ? 1 : 0),
        Variable<String>(paymentMethod.createdAt.toUtc().toIso8601String()),
      ],
    );
  }

  Future<void> deletePaymentMethod(String id) async {
    await _db.customUpdate(
      'UPDATE payment_methods SET is_deleted = 1 WHERE id = ?',
      variables: [Variable<String>(id)],
    );
  }

  static DateTime _parseDate(Object? value) {
    if (value is DateTime) return value;
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(
        (value * 1000).round(),
        isUtc: true,
      );
    }
    return DateTime.parse(value.toString()).toUtc();
  }
}
