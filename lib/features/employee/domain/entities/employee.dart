import '../../../../core/utils/uuid_generator.dart';

const _undefined = Object();

class EmployeeRole {
  EmployeeRole._();

  static const salesperson = 'salesperson';
  static const collector = 'collector';
  static const administrator = 'administrator';

  static String normalize(String value) {
    switch (value.trim().toLowerCase()) {
      case 'collector':
      case 'cobrador':
        return collector;
      case 'salesperson':
      case 'seller':
      case 'vendedor':
        return salesperson;
      case 'administrator':
      case 'admin':
      case 'manager':
      case 'administrador':
        return administrator;
      default:
        return salesperson;
    }
  }

  static String label(String value) {
    switch (normalize(value)) {
      case collector:
        return 'Cobrador';
      case administrator:
        return 'Administrador';
      default:
        return 'Vendedor';
    }
  }
}

class EmployeeEntity {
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

  const EmployeeEntity({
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

  factory EmployeeEntity.createNew({
    required String name,
    String? email,
    String? nickname,
    String? taxId,
    List<String> cityIds = const [],
    required bool isActive,
    double commissionPercent = 10,
    double collectionCommissionPercent = 10,
    String role = EmployeeRole.salesperson,
  }) =>
      EmployeeEntity(
        id: generateUuidV4(),
        name: name,
        email: email,
        nickname: nickname,
        taxId: taxId,
        cityIds: cityIds,
        isActive: isActive,
        createdAt: DateTime.now().toUtc(),
        commissionPercent: commissionPercent,
        collectionCommissionPercent: collectionCommissionPercent,
        role: EmployeeRole.normalize(role),
      );

  EmployeeEntity copyWith({
    String? id,
    String? name,
    Object? email = _undefined,
    Object? nickname = _undefined,
    Object? taxId = _undefined,
    Object? cityIds = _undefined,
    bool? isActive,
    DateTime? createdAt,
    double? commissionPercent,
    double? collectionCommissionPercent,
    String? role,
  }) =>
      EmployeeEntity(
        id: id ?? this.id,
        name: name ?? this.name,
        email: email == _undefined ? this.email : email as String?,
        nickname: nickname == _undefined ? this.nickname : nickname as String?,
        taxId: taxId == _undefined ? this.taxId : taxId as String?,
        cityIds: cityIds == _undefined
            ? this.cityIds
            : List<String>.from(cityIds as List<String>),
        isActive: isActive ?? this.isActive,
        createdAt: createdAt ?? this.createdAt,
        commissionPercent: commissionPercent ?? this.commissionPercent,
        collectionCommissionPercent:
            collectionCommissionPercent ?? this.collectionCommissionPercent,
        role: EmployeeRole.normalize(role ?? this.role),
      );
}
