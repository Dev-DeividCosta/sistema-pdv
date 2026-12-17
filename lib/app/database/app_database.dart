import 'package:drift/drift.dart';
import 'package:drift_sqlite_async/drift_sqlite_async.dart';
import 'package:powersync/powersync.dart' hide Table, Column;
import 'tables/customer_table.dart';
import 'tables/city_table.dart';
import 'tables/itinerary_items_table.dart';
import 'tables/product_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [
  Customers,
  Cities,
  ItineraryItems,
  Products,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 12;

  // --- ADICIONADO: Estratégia de Migração ---
  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 5) {
          // Quando atualizar da versão 4 para a 5, cria a nova tabela!
          await m.createTable(itineraryItems);
        }
        if (from < 6) {
          await m.createTable(products);
        }
        if (from < 7) {
          await _createSalesTables();
        }
        if (from < 8) {
          await _createPaymentTables();
        }
        if (from < 9) {
          await _createPaymentTables();
        }
        if (from < 10) {
          await ensureEmployeeVouchersTable();
        }
        if (from < 11) {
          await ensureSalesTables();
        }
        if (from < 12) {
          await ensureEmployeeVouchersTable();
        }
      },
    );
  }

  /// As tabelas de vendas e pagamentos agora são gerenciadas pelo PowerSync.
  /// Mantém os métodos para compatibilidade com as migrações Drift antigas.
  Future<void> ensureSalesTables() async {}

  Future<void> ensurePaymentTables() async {}

  Future<void> ensureEmployeeVouchersTable() async {
    // employee_vouchers é uma tabela sincronizada gerenciada pelo PowerSync.
    // Mantém este método para compatibilidade com migrações Drift antigas.
  }

  Future<void> ensureEmployeesTable() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS employees (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        email TEXT,
        nickname TEXT,
        tax_id TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        commission_percent REAL NOT NULL DEFAULT 10,
        collection_commission_percent REAL NOT NULL DEFAULT 10,
        role TEXT NOT NULL DEFAULT 'salesperson'
      )
    ''');
    var columns = await customSelect('PRAGMA table_info(employees)').get();
    var names = columns.map((row) => row.read<String>('name')).toSet();
    const legacyColumns = <String, String>{
      'nome': 'name',
      'apelido': 'nickname',
      'cpf': 'tax_id',
      'is_ativo': 'is_active',
      'tipo': 'role',
    };
    for (final entry in legacyColumns.entries) {
      if (names.contains(entry.key) && !names.contains(entry.value)) {
        await customStatement(
          'ALTER TABLE employees RENAME COLUMN ${entry.key} TO ${entry.value}',
        );
        names = {...names, entry.value};
      }
    }
    const missingColumns = <String, String>{
      'email': 'TEXT',
      'nickname': 'TEXT',
      'tax_id': 'TEXT',
      'is_active': 'INTEGER NOT NULL DEFAULT 1',
      'is_deleted': 'INTEGER NOT NULL DEFAULT 0',
      'created_at': 'TEXT',
      'commission_percent': 'REAL NOT NULL DEFAULT 10',
      'collection_commission_percent': 'REAL NOT NULL DEFAULT 10',
      'role': "TEXT NOT NULL DEFAULT 'salesperson'",
    };
    for (final entry in missingColumns.entries) {
      if (!names.contains(entry.key)) {
        await customStatement(
          'ALTER TABLE employees ADD COLUMN ${entry.key} ${entry.value}',
        );
      }
    }
    await customStatement('''
      UPDATE employees
      SET role = CASE lower(trim(role))
        WHEN 'cobrador' THEN 'collector'
        WHEN 'collector' THEN 'collector'
        WHEN 'administrador' THEN 'administrator'
        WHEN 'admin' THEN 'administrator'
        WHEN 'manager' THEN 'administrator'
        WHEN 'administrator' THEN 'administrator'
        ELSE 'salesperson'
      END
      WHERE lower(trim(role)) NOT IN ('salesperson', 'collector', 'administrator')
    ''');
  }

  // As tabelas sales, sale_items e sale_payments são views gerenciadas pelo
  // PowerSync. As migrações antigas continuam chamando esses métodos sem criar
  // tabelas físicas que colidiriam com as views sincronizadas.
  Future<void> _createSalesTables() async {}

  Future<void> _createPaymentTables() async {}

}

AppDatabase createDatabase(PowerSyncDatabase powerSyncDb) {
  final executor = SqliteAsyncDriftConnection(powerSyncDb.database);
  return AppDatabase(executor);
}
