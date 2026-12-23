import 'package:uuid/uuid.dart';

abstract final class PaymentStatus {
  static const completed = 'completed';
  static const pending = 'pending';
  static const cancelled = 'cancelled';

  static String normalize(String value) {
    switch (value) {
      case 'pagamento_concluido':
        return completed;
      case 'pendente':
        return pending;
      case 'cancelado':
        return cancelled;
      default:
        return value;
    }
  }
}

abstract final class PaymentType {
  static const regular = 'regular';
  static const downPayment = 'down_payment';
}

class PaymentEntity {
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

  const PaymentEntity({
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

  factory PaymentEntity.create({
    required String saleId,
    required int amountCents,
    required String? employeeId,
    String? paymentMethodId,
    String? paymentMethodName,
    DateTime? paidAt,
  }) {
    final now = DateTime.now().toUtc();
    return PaymentEntity(
      id: const Uuid().v4(),
      saleId: saleId,
      employeeId: employeeId,
      paymentMethodId: paymentMethodId,
      paymentMethodName: paymentMethodName,
      amountCents: amountCents,
      paymentStatus: PaymentStatus.completed,
      paymentType: PaymentType.regular,
      paidAt: (paidAt ?? now).toUtc(),
      createdAt: now,
    );
  }

  bool get isCompleted => PaymentStatus.normalize(paymentStatus) == PaymentStatus.completed;
  bool get isDownPayment => paymentType == PaymentType.downPayment;
}

String paymentStatusLabel(String status) {
  switch (PaymentStatus.normalize(status)) {
    case PaymentStatus.completed:
      return 'Pagamento concluído';
    case PaymentStatus.pending:
      return 'Pendente';
    case PaymentStatus.cancelled:
      return 'Cancelado';
    default:
      return status;
  }
}
