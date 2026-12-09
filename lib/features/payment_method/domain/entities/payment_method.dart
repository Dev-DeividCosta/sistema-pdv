import 'package:uuid/uuid.dart';

class PaymentMethodEntity {
  final String id;
  final String name;
  final bool isActive;
  final DateTime createdAt;

  const PaymentMethodEntity({
    required this.id,
    required this.name,
    required this.isActive,
    required this.createdAt,
  });

  factory PaymentMethodEntity.createNew({
    required String name,
    required bool isActive,
  }) => PaymentMethodEntity(
        id: const Uuid().v4(),
        name: name,
        isActive: isActive,
        createdAt: DateTime.now().toUtc(),
      );

  PaymentMethodEntity copyWith({
    String? id,
    String? name,
    bool? isActive,
    DateTime? createdAt,
  }) => PaymentMethodEntity(
        id: id ?? this.id,
        name: name ?? this.name,
        isActive: isActive ?? this.isActive,
        createdAt: createdAt ?? this.createdAt,
      );
}
