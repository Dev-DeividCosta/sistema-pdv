import 'package:drift/drift.dart';

class Products extends Table {
  TextColumn get id => text()();
  TextColumn get barcode => text().nullable().named('barcode')();
  TextColumn get name => text().named('name')();
  RealColumn get costPrice => real().named('cost_price')();
  RealColumn get salePrice => real().named('sale_price')();
  IntColumn get stockQuantity =>
      integer().named('stock_quantity').withDefault(const Constant(0))();
  BoolColumn get isActive =>
      boolean().named('is_active').withDefault(const Constant(true))();
  TextColumn get description => text().nullable().named('description')();
  IntColumn get minimumStock =>
      integer().named('minimum_stock').withDefault(const Constant(0))();
  DateTimeColumn get createdAt =>
      dateTime().named('created_at').withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt =>
      dateTime().named('updated_at').withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
