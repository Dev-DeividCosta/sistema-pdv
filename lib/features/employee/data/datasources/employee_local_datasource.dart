import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';

import '../../../../app/database/app_database.dart';
import '../../domain/entities/employee.dart';
import '../../domain/utils/employee_normalizer.dart';
import '../models/employee_model.dart';

class EmployeeLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase _powerSyncDb;
  bool _legacyRowsNormalized = false;

  EmployeeLocalDataSource(this._db, this._powerSyncDb);

  Stream<List<EmployeeModel>> watchEmployees() async* {
    await _db.ensureEmployeesTable();
    await _normalizeLegacyRows();
    yield* _powerSyncDb
        .watch('''
          SELECT id, name, email, nickname, tax_id, is_active, is_deleted,
                 created_at, commission_percent, collection_commission_percent, role
          FROM employees
          WHERE is_deleted = 0
          ORDER BY lower(name)
        ''')
        .map((rows) => rows
            .map((row) => EmployeeModel.fromRow(row))
        .toList(growable: false));
  }

  Future<void> _normalizeLegacyRows() async {
    if (_legacyRowsNormalized) return;
    final rows = await _db.customSelect(
      'SELECT id, name, nickname, tax_id, role FROM employees',
    ).get();
    for (final row in rows) {
      final rawName = row.read<String>('name');
      final rawNickname = row.readNullable<String>('nickname');
      final rawTaxId = row.readNullable<String>('tax_id');
      final rawRole = row.read<String>('role');
      final name = EmployeeNormalizer.normalizePersonName(rawName);
      final nicknameText = EmployeeNormalizer.normalizeOptionalText(rawNickname);
      final nickname = nicknameText == null
          ? null
          : EmployeeNormalizer.normalizePersonName(nicknameText);
      final taxId = EmployeeNormalizer.normalizeTaxId(rawTaxId);
      final role = EmployeeRole.normalize(rawRole);
      if (name != rawName ||
          nickname != rawNickname ||
          taxId != rawTaxId ||
          role != rawRole) {
        await _db.customUpdate(
          '''
          UPDATE employees
          SET name = ?, nickname = ?, tax_id = ?, role = ?
          WHERE id = ?
          ''',
          variables: [
            Variable<String>(name),
            Variable<String>(nickname),
            Variable<String>(taxId),
            Variable<String>(role),
            Variable<String>(row.read<String>('id')),
          ],
        );
      }
    }
    _legacyRowsNormalized = true;
  }

  Future<void> saveEmployee(EmployeeModel employee) async {
    await _db.ensureEmployeesTable();
    await _db.customInsert(
      '''
      INSERT OR REPLACE INTO employees (
        id, name, email, nickname, tax_id, is_active, is_deleted, created_at,
        commission_percent, collection_commission_percent, role
      ) VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?, ?, ?)
      ''',
      variables: [
        Variable<String>(employee.id),
        Variable<String>(employee.name),
        Variable<String>(employee.email),
        Variable<String>(employee.nickname),
        Variable<String>(employee.taxId),
        Variable<int>(employee.isActive ? 1 : 0),
        Variable<String>(employee.createdAt.toUtc().toIso8601String()),
        Variable<double>(employee.commissionPercent),
        Variable<double>(employee.collectionCommissionPercent),
        Variable<String>(employee.role),
      ],
    );
  }

  Future<void> deleteEmployee(String id) async {
    await _db.ensureEmployeesTable();
    await _db.customUpdate(
      'UPDATE employees SET is_deleted = 1 WHERE id = ?',
      variables: [Variable<String>(id)],
    );
  }
}
