class EmployeeVoucherEntity {
  final String id;
  final String employeeId;
  final DateTime voucherDate;
  final int amountCents;
  final String? observations;
  final DateTime createdAt;

  const EmployeeVoucherEntity({
    required this.id,
    required this.employeeId,
    required this.voucherDate,
    required this.amountCents,
    this.observations,
    required this.createdAt,
  });
}
