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
        await _createSalesTables();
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

  /// As vendas permanecem locais neste MVP, mas são criadas no mesmo banco
  /// para que o fechamento transacional e o histórico sobrevivam ao reinício.
  /// Garante as tabelas de vendas também quando o arquivo SQLite já existia
  /// antes da migração 7 ou quando a migração não foi executada pelo executor.
  Future<void> ensureSalesTables() => _createSalesTables();

  Future<void> ensureEmployeeVouchersTable() async {
    await ensureEmployeesTable();
    await customStatement('''
      CREATE TABLE IF NOT EXISTS employee_vouchers (
        id TEXT NOT NULL PRIMARY KEY,
        employee_id TEXT NOT NULL,
        date TEXT NOT NULL,
        amount_cents INTEGER NOT NULL,
        observations TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    var columns = await customSelect('PRAGMA table_info(employee_vouchers)').get();
    var names = columns.map((row) => row.read<String>('name')).toSet();
    if (names.contains('amount_centavos') && !names.contains('amount_cents')) {
      await customStatement(
        'ALTER TABLE employee_vouchers RENAME COLUMN amount_centavos TO amount_cents',
      );
      names = {...names, 'amount_cents'};
    }
    if (!names.contains('observations')) {
      await customStatement('ALTER TABLE employee_vouchers ADD COLUMN observations TEXT');
    }
  }

  Future<void> ensureEmployeesTable() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS employees (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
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
        ELSE 'salesperson'
      END
      WHERE lower(trim(role)) NOT IN ('salesperson', 'collector')
    ''');
  }

  Future<void> _createSalesTables() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sales (
        id TEXT NOT NULL PRIMARY KEY,
        customer_id TEXT,
        employee_id TEXT,
        status TEXT NOT NULL DEFAULT 'completed',
        payment_method TEXT,
        installments INTEGER NOT NULL DEFAULT 1,
        subtotal_centavos INTEGER NOT NULL DEFAULT 0,
        discount_centavos INTEGER NOT NULL DEFAULT 0,
        total_centavos INTEGER NOT NULL DEFAULT 0,
        sold_at TEXT NOT NULL,
        created_at TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
    try {
      await customStatement('ALTER TABLE sales ADD COLUMN employee_id TEXT');
    } catch (_) {
      // Coluna já existe em bancos criados com a versão atual.
    }
    try {
      await customStatement('ALTER TABLE sales ADD COLUMN installments INTEGER NOT NULL DEFAULT 1');
    } catch (_) {
      // Coluna já existe em bancos criados com a versão atual.
    }
    await customStatement("UPDATE sales SET status = 'returned' WHERE status IN ('cancelled', 'cancelado')");
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sale_items (
        id TEXT NOT NULL PRIMARY KEY,
        sale_id TEXT NOT NULL,
        product_id TEXT NOT NULL,
        product_name TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        unit_price_centavos INTEGER NOT NULL,
        total_centavos INTEGER NOT NULL
      )
    ''');
    final saleItemColumns = await customSelect('PRAGMA table_info(sale_items)').get();
    final hasLegacyProductName =
        saleItemColumns.any((row) => row.read<String>('name') == 'product_nome');
    final hasProductName =
        saleItemColumns.any((row) => row.read<String>('name') == 'product_name');
    if (hasLegacyProductName && !hasProductName) {
      await customStatement(
        'ALTER TABLE sale_items RENAME COLUMN product_nome TO product_name',
      );
    }
    await _createPaymentTables();
  }

  Future<void> ensurePaymentTables() => _createPaymentTables();

  Future<void> _createPaymentTables() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sale_payments (
        id TEXT NOT NULL PRIMARY KEY,
        sale_id TEXT NOT NULL,
        employee_id TEXT,
        payment_method_id TEXT,
        amount_centavos INTEGER NOT NULL,
        payment_status TEXT NOT NULL DEFAULT 'pagamento_concluido',
        paid_at TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    try {
      await customStatement('ALTER TABLE sale_payments ADD COLUMN payment_method_id TEXT');
    } catch (_) {
      // Coluna já existe em bancos criados com a versão atual ou migrados.
    }
  }
}

AppDatabase createDatabase(PowerSyncDatabase powerSyncDb) {
  final executor = SqliteAsyncDriftConnection(powerSyncDb.database);
  return AppDatabase(executor);
}
