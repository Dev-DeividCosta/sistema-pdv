import '../entities/city.dart';
import '../repositories/city_repository.dart';
import '../utils/city_name_utils.dart';

class SaveCityUseCase {
  final CityRepository _repository;

  SaveCityUseCase(this._repository);

  Future<void> call(CityEntity city) {
    final name = CityNameUtils.normalizeForSave(city.name);
    final state = city.state.trim();
    if (name.isEmpty) throw Exception('O nome da cidade é obrigatório.');
    if (state.isEmpty) throw Exception('O estado é obrigatório.');
    return _repository.saveCity(city.copyWith(name: name, state: state));
  }
}
