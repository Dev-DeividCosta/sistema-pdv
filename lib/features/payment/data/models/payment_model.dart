import '../../domain/entities/payment.dart';

class PaymentModel {
  final String id;
  final String saleId;
  final String? employeeId;
  final String? paymentMethodId;
  final String? paymentMethodName;
  final int amountCents;
  final String paymentStatus;
  final String paymentType;
  final DateTime paidAt;
  final DateTime createdAt;

  const PaymentModel({
    required this.id,
    required this.saleId,
    this.employeeId,
    this.paymentMethodId,
    this.paymentMethodName,
    required this.amountCents,
    required this.paymentStatus,
    this.paymentType = PaymentType.regular,
    required this.paidAt,
    required this.createdAt,
  });

  factory PaymentModel.fromEntity(PaymentEntity entity) => PaymentModel(
        id: entity.id,
        saleId: entity.saleId,
        employeeId: entity.employeeId,
        paymentMethodId: entity.paymentMethodId,
        paymentMethodName: entity.paymentMethodName,
        amountCents: entity.amountCents,
        paymentStatus: entity.paymentStatus,
        paymentType: entity.paymentType,
        paidAt: entity.paidAt,
        createdAt: entity.createdAt,
      );

  PaymentEntity toEntity() => PaymentEntity(
        id: id,
        saleId: saleId,
        employeeId: employeeId,
        paymentMethodId: paymentMethodId,
        paymentMethodName: paymentMethodName,
        amountCents: amountCents,
        paymentStatus: PaymentStatus.normalize(paymentStatus),
        paymentType: paymentType,
        paidAt: paidAt,
        createdAt: createdAt,
      );
}
