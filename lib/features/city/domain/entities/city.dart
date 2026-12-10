import '../../../../core/utils/uuid_generator.dart';

class CityEntity {
  final String id;
  final String name;
  final String state;
  final bool isActive;
  final DateTime? createdAt;

  const CityEntity({
    required this.id,
    required this.name,
    required this.state,
    required this.isActive,
    this.createdAt,
  });

  factory CityEntity.createNew({
    required String name,
    required String state,
    bool isActive = true,
  }) => CityEntity(
        id: generateUuidV4(),
        name: name,
        state: state,
        isActive: isActive,
        createdAt: DateTime.now().toUtc(),
      );

  CityEntity copyWith({
    String? id,
    String? name,
    String? state,
    bool? isActive,
    DateTime? createdAt,
  }) => CityEntity(
        id: id ?? this.id,
        name: name ?? this.name,
        state: state ?? this.state,
        isActive: isActive ?? this.isActive,
        createdAt: createdAt ?? this.createdAt,
      );
}
