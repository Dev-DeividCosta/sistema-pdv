import 'package:drift/drift.dart';

class Customers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get nickname => text().nullable()();
  TextColumn get taxId => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get addressNumber => text().nullable()();
  TextColumn get addressComplement => text().nullable()();
  TextColumn get neighborhood => text().nullable()();
  TextColumn get cityId => text().nullable()();
  TextColumn get stateCode => text().nullable()();
  TextColumn get postalCode => text().nullable()();
  TextColumn get landlinePhone => text().nullable()();
  TextColumn get mobilePhone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
