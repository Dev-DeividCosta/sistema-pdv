import '../../domain/entities/employee_voucher.dart';

class EmployeeVoucherModel extends EmployeeVoucherEntity {
  const EmployeeVoucherModel({
    required super.id,
    required super.employeeId,
    required super.voucherDate,
    required super.amountCents,
    super.observations,
    required super.createdAt,
  });

  factory EmployeeVoucherModel.fromRow(Map<String, dynamic> row) {
    return EmployeeVoucherModel(
      id: '${row['id']}',
      employeeId: '${row['employee_id']}',
      voucherDate: DateTime.parse('${row['voucher_date']}').toLocal(),
      amountCents: _asInt(row['amount_cents']),
      observations: row['observations'] as String?,
      createdAt: DateTime.parse('${row['created_at']}').toLocal(),
    );
  }

  EmployeeVoucherEntity toEntity() => EmployeeVoucherEntity(
        id: id,
        employeeId: employeeId,
        voucherDate: voucherDate,
        amountCents: amountCents,
        observations: observations,
        createdAt: createdAt,
      );

  static int _asInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
