import '../../domain/entities/company.dart';

class CompanyModel {
  final String id;
  final String legalName;
  final String? tradeName;
  final String? taxId;
  final String? phone;
  final String? email;
  final String? address;
  final String? addressNumber;
  final String? addressComplement;
  final String? district;
  final String? city;
  final String? state;
  final String? postalCode;
  final bool isActive;
  final DateTime createdAt;

  const CompanyModel({
    required this.id,
    required this.legalName,
    this.tradeName,
    this.taxId,
    this.phone,
    this.email,
    this.address,
    this.addressNumber,
    this.addressComplement,
    this.district,
    this.city,
    this.state,
    this.postalCode,
    required this.isActive,
    required this.createdAt,
  });

  factory CompanyModel.fromRow(Map<String, dynamic> row) => CompanyModel(
        id: row['id'] as String,
        legalName: row['legal_name'] as String,
        tradeName: row['trade_name'] as String?,
        taxId: row['tax_id'] as String?,
        phone: row['phone'] as String?,
        email: row['email'] as String?,
        address: row['address'] as String?,
        addressNumber: row['address_number'] as String?,
        addressComplement: row['address_complement'] as String?,
        district: row['district'] as String?,
        city: row['city'] as String?,
        state: row['state'] as String?,
        postalCode: row['postal_code'] as String?,
        isActive: (row['is_active'] as num? ?? 1) != 0,
        createdAt: _parseDate(row['created_at']),
      );

  static DateTime _parseDate(Object? value) {
    if (value is DateTime) return value.toUtc();
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch((value * 1000).round(), isUtc: true);
    }
    return DateTime.parse(value.toString()).toUtc();
  }

  factory CompanyModel.fromEntity(CompanyEntity entity) => CompanyModel(
        id: entity.id,
        legalName: entity.legalName,
        tradeName: entity.tradeName,
        taxId: entity.taxId,
        phone: entity.phone,
        email: entity.email,
        address: entity.address,
        addressNumber: entity.addressNumber,
        addressComplement: entity.addressComplement,
        district: entity.district,
        city: entity.city,
        state: entity.state,
        postalCode: entity.postalCode,
        isActive: entity.isActive,
        createdAt: entity.createdAt,
      );

  CompanyEntity toEntity() => CompanyEntity(
        id: id,
        legalName: legalName,
        tradeName: tradeName,
        taxId: taxId,
        phone: phone,
        email: email,
        address: address,
        addressNumber: addressNumber,
        addressComplement: addressComplement,
        district: district,
        city: city,
        state: state,
        postalCode: postalCode,
        isActive: isActive,
        createdAt: createdAt,
      );
}
