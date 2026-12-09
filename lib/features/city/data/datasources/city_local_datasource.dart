import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';
import '../../../../app/database/app_database.dart';

class CityLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase _powerSyncDb;

  CityLocalDataSource(this._db, this._powerSyncDb);

  Stream<List<City>> watchCities() {
    return _powerSyncDb
        .watch(
          '''
          SELECT id, name, state, is_active, is_deleted, created_at
          FROM cities
          WHERE is_deleted = 0
          ''',
        )
        .map(
          (rows) => rows
              .map(
                (row) => City(
                  id: row['id'] as String,
                  name: row['name'] as String,
                  state: row['state'] as String,
                  isActive: (row['is_active'] as num? ?? 1) != 0,
                  isDeleted: (row['is_deleted'] as num? ?? 0) != 0,
                  createdAt: _parseDate(row['created_at']),
                ),
              )
              .toList(),
        );
  }

  static DateTime _parseDate(Object? value) {
    if (value is DateTime) return value;
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch((value * 1000).round(), isUtc: true);
    }
    return DateTime.parse(value.toString()).toUtc();
  }

  Future<void> saveCity(CitiesCompanion city) async {
    await _db.into(_db.cities).insert(city, mode: InsertMode.insertOrReplace);
  }

  Future<void> deleteCity(String id) async {
    await (_db.update(_db.cities)..where((table) => table.id.equals(id))).write(
      const CitiesCompanion(isDeleted: Value(true)),
    );
  }
}
