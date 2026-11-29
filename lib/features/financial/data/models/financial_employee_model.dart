import '../../domain/entities/financial_employee.dart';
class FinancialEmployeeModel {
  final String id;
  final String name;
  final String type;
  const FinancialEmployeeModel({required this.id, required this.name, this.type = 'Vendedor'});
  FinancialEmployee toEntity() => FinancialEmployee(id: id, name: name, type: type);
}
