import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';

import '../../../../app/database/app_database.dart';
import '../../domain/entities/customer.dart';
import '../models/customer_model.dart';

class CustomerLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase? _powerSyncDb;

  /// O segundo argumento é opcional apenas para operações locais isoladas e testes.
  /// A aplicação deve fornecê-lo para que watchCustomers observe mudanças do PowerSync.
  CustomerLocalDataSource(this._db, [this._powerSyncDb]);

  static const String _customersQuery = '''
    SELECT id, name, nickname, tax_id, address, address_number,
           address_complement, neighborhood, city_id, state_code,
           postal_code, landline_phone, mobile_phone, email, notes,
           is_active, is_deleted, created_at
    FROM customers
    WHERE COALESCE(is_deleted, 0) = 0
    ORDER BY lower(name)
  ''';

  /// Escuta mudanças locais e sincronizadas usando o watcher do PowerSync,
  /// no mesmo padrão das features de cidades e produtos.
  Stream<List<CustomerEntity>> watchCustomers() {
    final powerSyncDb = _powerSyncDb;
    if (powerSyncDb == null) {
      throw StateError(
        'PowerSyncDatabase é obrigatório para observar clientes em tempo real.',
      );
    }

    return powerSyncDb
        .watch(_customersQuery)
        .map((rows) => rows.map(CustomerModel.fromRow).toList(growable: false));
  }

  /// Leitura pontual mantida para operações locais e testes.
  /// A interface deve usar watchCustomers para receber atualizações automáticas.
  Future<List<Customer>> getCustomers() {
    return (_db.select(_db.customers)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  /// Persiste um cliente sem usar UPSERT.
  ///
  /// A tabela sincronizada pelo PowerSync é exposta ao Drift como uma view.
  /// SQLite não permite ON CONFLICT DO UPDATE em views, portanto o fluxo
  /// consulta a existência e executa INSERT ou UPDATE separado.
  Future<void> saveCustomer(CustomersCompanion customer) async {
    final id = customer.id.value;
    if (id.isEmpty) {
      throw StateError('Não foi possível salvar o cliente sem um identificador.');
    }

    final existing = await (_db.select(_db.customers)
          ..where((table) => table.id.equals(id)))
        .getSingleOrNull();

    if (existing == null) {
      await _db.into(_db.customers).insert(customer);
    } else {
      await (_db.update(_db.customers)..where((table) => table.id.equals(id)))
          .write(customer.copyWith(id: const Value.absent()));
    }
  }

  /// Soft delete: marca o cliente como removido sem excluir o registro remoto.
  Future<void> deleteCustomer(String id) async {
    await (_db.update(_db.customers)..where((table) => table.id.equals(id))).write(
      const CustomersCompanion(isDeleted: Value(true)),
    );
  }
}
