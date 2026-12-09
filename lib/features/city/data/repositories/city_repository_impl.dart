import 'package:drift/drift.dart';
import '../../../../app/database/app_database.dart';
import '../../domain/entities/city.dart';
import '../../domain/repositories/city_repository.dart';
import '../../domain/utils/city_name_utils.dart';
import '../datasources/city_local_datasource.dart';
import '../models/city_model.dart';

class CityRepositoryImpl implements CityRepository {
  final CityLocalDataSource _localDataSource;

  CityRepositoryImpl(this._localDataSource);

  @override
  Stream<List<CityEntity>> watchCities() => _localDataSource
      .watchCities()
      .map((rows) => rows.map((row) => row.toEntity()).toList()..sort((a, b) => CityNameUtils.compare(a.name, b.name)));

  @override
  Future<void> saveCity(CityEntity city) {
    return _localDataSource.saveCity(CitiesCompanion(
      id: Value(city.id),
      name: Value(city.name),
      state: Value(city.state),
      isActive: Value(city.isActive),
      isDeleted: const Value(false),
      createdAt: Value(city.createdAt ?? DateTime.now().toUtc()),
    ));
  }

  @override
  Future<void> deleteCity(String id) => _localDataSource.deleteCity(id);
}
