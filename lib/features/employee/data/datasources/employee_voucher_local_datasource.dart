import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';

import '../../../../app/database/app_database.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../domain/entities/employee_voucher.dart';
import '../models/employee_voucher_model.dart';

class EmployeeVoucherLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase _powerSyncDb;

  EmployeeVoucherLocalDataSource(this._db, this._powerSyncDb);

  Stream<List<EmployeeVoucherModel>> watchVouchers(String employeeId) {
    return _powerSyncDb
        .watch(
          '''
          SELECT id, employee_id, voucher_date, amount_cents, observations, created_at
          FROM employee_vouchers
          WHERE employee_id = ?
          ORDER BY voucher_date DESC, created_at DESC
          ''',
          parameters: [employeeId],
          triggerOnTables: const ['employee_vouchers'],
        )
        .map((rows) => rows
            .map(EmployeeVoucherModel.fromRow)
            .toList(growable: false));
  }

  Future<void> saveVoucher(EmployeeVoucherEntity voucher) async {
    final observations = voucher.observations?.trim();
    final normalizedObservations =
        observations == null || observations.isEmpty ? null : observations;
    final existing = await _powerSyncDb.getAll(
      'SELECT id FROM employee_vouchers WHERE id = ? LIMIT 1',
      [voucher.id],
    );

    await _db.transaction(() async {
      if (existing.isEmpty) {
        await _db.customInsert(
          '''
          INSERT INTO employee_vouchers (
            id, employee_id, voucher_date, amount_cents, observations, created_at
          ) VALUES (?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable<String>(voucher.id.isEmpty ? generateUuidV4() : voucher.id),
            Variable<String>(voucher.employeeId),
            Variable<String>(voucher.voucherDate.toUtc().toIso8601String()),
            Variable<int>(voucher.amountCents),
            Variable<String>(normalizedObservations ?? ''),
            Variable<String>(voucher.createdAt.toUtc().toIso8601String()),
          ],
        );
      } else {
        await _db.customUpdate(
          '''
          UPDATE employee_vouchers
          SET voucher_date = ?, amount_cents = ?, observations = ?
          WHERE id = ?
          ''',
          variables: [
            Variable<String>(voucher.voucherDate.toUtc().toIso8601String()),
            Variable<int>(voucher.amountCents),
            Variable<String>(normalizedObservations ?? ''),
            Variable<String>(voucher.id),
          ],
        );
      }
    });
  }

  Future<void> deleteVoucher(String id) async {
    await _db.customUpdate(
      'DELETE FROM employee_vouchers WHERE id = ?',
      variables: [Variable<String>(id)],
    );
  }
}
