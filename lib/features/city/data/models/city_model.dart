import '../../../../app/database/app_database.dart' as db;
import '../../domain/entities/city.dart';

extension CityModelMapper on db.City {
  CityEntity toEntity() => CityEntity(
        id: id,
        name: name,
        state: state,
        isActive: isActive,
        createdAt: createdAt,
      );
}
