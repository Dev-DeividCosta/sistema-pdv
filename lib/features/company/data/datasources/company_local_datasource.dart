import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';

import '../../../../app/database/app_database.dart';
import '../models/company_model.dart';

class CompanyLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase _powerSyncDb;

  CompanyLocalDataSource(this._db, this._powerSyncDb);

  Stream<CompanyModel?> watchCompany() async* {
    await _migrateLegacyCompanyIfNeeded();
    yield* _powerSyncDb
        .watch('''
          SELECT id, legal_name, trade_name, tax_id, phone, email, address,
                 address_number, address_complement, district, city, state,
                 postal_code, is_active, created_at
          FROM companies
          WHERE is_deleted = 0
          ORDER BY created_at
          LIMIT 1
        ''')
        .map((rows) => rows.isEmpty ? null : CompanyModel.fromRow(rows.first));
  }

  Future<void> _migrateLegacyCompanyIfNeeded() async {
    final legacyTable = await _db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'company'",
    ).get();
    if (legacyTable.isEmpty) return;

    final currentRows = await _db.customSelect(
      'SELECT id FROM companies LIMIT 1',
    ).get();
    if (currentRows.isNotEmpty) return;

    await _db.customStatement('''
      INSERT OR IGNORE INTO companies (
        id, legal_name, trade_name, tax_id, phone, email, address,
        address_number, address_complement, district, city, state,
        postal_code, is_active, is_deleted, created_at
      )
      SELECT id, razao_social, nome_fantasia, cnpj, telefone, email,
             endereco, numero, complemento, bairro, cidade, uf, cep,
             is_ativo, is_deleted, created_at
      FROM company
      WHERE is_deleted = 0
      ORDER BY created_at
      LIMIT 1
    ''');
  }

  Future<void> saveCompany(CompanyModel company) async {
    await _db.customInsert(
      '''
      INSERT OR REPLACE INTO companies (
        id, legal_name, trade_name, tax_id, phone, email, address,
        address_number, address_complement, district, city, state,
        postal_code, is_active, is_deleted, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?)
      ''',
      variables: [
        Variable<String>(company.id),
        Variable<String>(company.legalName),
        Variable<String>(company.tradeName),
        Variable<String>(company.taxId),
        Variable<String>(company.phone),
        Variable<String>(company.email),
        Variable<String>(company.address),
        Variable<String>(company.addressNumber),
        Variable<String>(company.addressComplement),
        Variable<String>(company.district),
        Variable<String>(company.city),
        Variable<String>(company.state),
        Variable<String>(company.postalCode),
        Variable<int>(company.isActive ? 1 : 0),
        Variable<String>(company.createdAt.toUtc().toIso8601String()),
      ],
    );
  }
}
