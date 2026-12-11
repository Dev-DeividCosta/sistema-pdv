import '../../domain/entities/employee.dart';

class EmployeeModel {
  final String id;
  final String name;
  final String? email;
  final String? nickname;
  final String? taxId;
  final List<String> cityIds;
  final bool isActive;
  final DateTime createdAt;
  final double commissionPercent;
  final double collectionCommissionPercent;
  final String role;

  const EmployeeModel({
    required this.id,
    required this.name,
    this.email,
    this.nickname,
    this.taxId,
    this.cityIds = const [],
    required this.isActive,
    required this.createdAt,
    this.commissionPercent = 10,
    this.collectionCommissionPercent = 10,
    this.role = EmployeeRole.salesperson,
  });

  factory EmployeeModel.fromRow(Map<String, Object?> row) {
    final createdAtValue = row['created_at'];
    final createdAt = createdAtValue is DateTime
        ? createdAtValue.toUtc()
        : DateTime.tryParse(createdAtValue?.toString() ?? '')?.toUtc() ??
              DateTime.now().toUtc();
    final rawCityIds = row['city_ids']?.toString();
    final cityIds = rawCityIds == null || rawCityIds.trim().isEmpty
        ? const <String>[]
        : rawCityIds.split(',').where((id) => id.trim().isNotEmpty).toSet().toList();

    return EmployeeModel(
      id: row['id'] as String,
      name: row['name'] as String? ?? '',
      email: row['email'] as String?,
      nickname: row['nickname'] as String?,
      taxId: row['tax_id'] as String?,
      cityIds: cityIds,
      isActive: (row['is_active'] as num? ?? 1) != 0,
      commissionPercent: (row['commission_percent'] as num?)?.toDouble() ?? 10,
      collectionCommissionPercent:
          (row['collection_commission_percent'] as num?)?.toDouble() ?? 10,
      role: EmployeeRole.normalize(row['role'] as String? ?? EmployeeRole.salesperson),
      createdAt: createdAt,
    );
  }

  EmployeeEntity toEntity() => EmployeeEntity(
        id: id,
        name: name,
        email: email,
        nickname: nickname,
        taxId: taxId,
        cityIds: cityIds,
        isActive: isActive,
        createdAt: createdAt,
        commissionPercent: commissionPercent,
        collectionCommissionPercent: collectionCommissionPercent,
        role: role,
      );
}
