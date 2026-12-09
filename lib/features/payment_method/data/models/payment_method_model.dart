import '../../domain/entities/payment_method.dart';

class PaymentMethodModel {
  final String id;
  final String name;
  final bool isActive;
  final DateTime createdAt;

  const PaymentMethodModel({
    required this.id,
    required this.name,
    required this.isActive,
    required this.createdAt,
  });

  PaymentMethodEntity toEntity() => PaymentMethodEntity(
        id: id,
        name: name,
        isActive: isActive,
        createdAt: createdAt,
      );
}
