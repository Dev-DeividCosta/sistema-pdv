import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sistema_pdv/app/database/app_database.dart';
import 'package:sistema_pdv/features/customer/data/datasources/customer_local_datasource.dart';

void main() {
  late AppDatabase db;
  late CustomerLocalDataSource dataSource;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dataSource = CustomerLocalDataSource(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('Salva um cliente no SQLite local e retorna na listagem', () async {
    const customerToSave = CustomersCompanion(
      id: Value('123e4567-e89b-42d3-a456-426614174000'),
      name: Value('Cliente Teste Ltda'),
      email: Value('teste@empresa.com'),
      mobilePhone: Value('75999999999'),
      isActive: Value(true),
      isDeleted: Value(false),
    );

    await dataSource.saveCustomer(customerToSave);

    final customers = await dataSource.getCustomers();

    expect(customers, hasLength(1));

    final savedCustomer = customers.single;
    expect(savedCustomer.id, '123e4567-e89b-42d3-a456-426614174000');
    expect(savedCustomer.name, 'Cliente Teste Ltda');
    expect(savedCustomer.email, 'teste@empresa.com');
    expect(savedCustomer.mobilePhone, '75999999999');
    expect(savedCustomer.isActive, isTrue);
  });
}
