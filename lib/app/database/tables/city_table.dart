import 'package:drift/drift.dart';

class Cities extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().named('name')();
  TextColumn get state => text().named('state')();

  BoolColumn get isActive =>
      boolean().named('is_active').withDefault(const Constant(true))();

  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
