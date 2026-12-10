import '../../domain/entities/financial_entry.dart';

class FinancialEntryModel {
  final String saleId;
  final String? employeeId;
  final int amountCents;
  final int paidCents;
  final int pendingCents;
  final DateTime soldAt;
  final String city;
  final String saleStatus;
  final String customerName;
  final String? paymentMethod;
  final int installments;
  final String itemsSummary;
  final int itemCount;

  const FinancialEntryModel({
    this.saleId = '',
    this.employeeId,
    required this.amountCents,
    this.paidCents = 0,
    this.pendingCents = 0,
    required this.soldAt,
    required this.city,
    required this.saleStatus,
    this.customerName = 'Cliente Não informado',
    this.paymentMethod,
    this.installments = 1,
    this.itemsSummary = '',
    this.itemCount = 0,
  });

  FinancialEntry toEntity() => FinancialEntry(
        saleId: saleId,
        employeeId: employeeId,
        amountCents: amountCents,
        paidCents: paidCents,
        pendingCents: pendingCents,
        soldAt: soldAt,
        city: city,
        saleStatus: saleStatus,
        customerName: customerName,
        paymentMethod: paymentMethod,
        installments: installments,
        itemsSummary: itemsSummary,
        itemCount: itemCount,
      );
}
