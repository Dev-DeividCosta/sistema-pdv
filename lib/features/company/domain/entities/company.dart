import '../../../../core/utils/uuid_generator.dart';

const _undefined = Object();

class CompanyEntity {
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

  const CompanyEntity({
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

  factory CompanyEntity.createNew({
    required String legalName,
    String? tradeName,
    String? taxId,
    String? phone,
    String? email,
    String? address,
    String? addressNumber,
    String? addressComplement,
    String? district,
    String? city,
    String? state,
    String? postalCode,
    required bool isActive,
  }) {
    return CompanyEntity(
      id: generateUuidV4(),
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
      createdAt: DateTime.now().toUtc(),
    );
  }

  CompanyEntity copyWith({
    String? id,
    String? legalName,
    Object? tradeName = _undefined,
    Object? taxId = _undefined,
    Object? phone = _undefined,
    Object? email = _undefined,
    Object? address = _undefined,
    Object? addressNumber = _undefined,
    Object? addressComplement = _undefined,
    Object? district = _undefined,
    Object? city = _undefined,
    Object? state = _undefined,
    Object? postalCode = _undefined,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return CompanyEntity(
      id: id ?? this.id,
      legalName: legalName ?? this.legalName,
      tradeName: tradeName == _undefined ? this.tradeName : tradeName as String?,
      taxId: taxId == _undefined ? this.taxId : taxId as String?,
      phone: phone == _undefined ? this.phone : phone as String?,
      email: email == _undefined ? this.email : email as String?,
      address: address == _undefined ? this.address : address as String?,
      addressNumber: addressNumber == _undefined ? this.addressNumber : addressNumber as String?,
      addressComplement: addressComplement == _undefined ? this.addressComplement : addressComplement as String?,
      district: district == _undefined ? this.district : district as String?,
      city: city == _undefined ? this.city : city as String?,
      state: state == _undefined ? this.state : state as String?,
      postalCode: postalCode == _undefined ? this.postalCode : postalCode as String?,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
