import '../../../../core/utils/uuid_generator.dart';

const _undefined = Object();

class CustomerEntity {
  final String id;
  final String name;
  final String? nickname;
  final String? taxId;
  final String? address;
  final String? addressNumber;
  final String? addressComplement;
  final String? neighborhood;
  final String? cityId;
  final String? stateCode;
  final String? postalCode;
  final String? landlinePhone;
  final String? mobilePhone;
  final String? email;
  final String? notes;
  final bool isActive;
  final DateTime createdAt;

  const CustomerEntity({
    required this.id,
    required this.name,
    this.nickname,
    this.taxId,
    this.address,
    this.addressNumber,
    this.addressComplement,
    this.neighborhood,
    this.cityId,
    this.stateCode,
    this.postalCode,
    this.landlinePhone,
    this.mobilePhone,
    this.email,
    this.notes,
    required this.isActive,
    required this.createdAt,
  });

  factory CustomerEntity.createNew({
    required String name,
    String? nickname,
    String? taxId,
    String? address,
    String? addressNumber,
    String? addressComplement,
    String? neighborhood,
    String? cityId,
    String? stateCode,
    String? postalCode,
    String? landlinePhone,
    String? mobilePhone,
    String? email,
    String? notes,
    required bool isActive,
  }) => CustomerEntity(
        id: generateUuidV4(),
        name: name,
        nickname: nickname,
        taxId: taxId,
        address: address,
        addressNumber: addressNumber,
        addressComplement: addressComplement,
        neighborhood: neighborhood,
        cityId: cityId,
        stateCode: stateCode,
        postalCode: postalCode,
        landlinePhone: landlinePhone,
        mobilePhone: mobilePhone,
        email: email,
        notes: notes,
        isActive: isActive,
        createdAt: DateTime.now().toUtc(),
      );

  CustomerEntity copyWith({
    String? id,
    String? name,
    Object? nickname = _undefined,
    Object? taxId = _undefined,
    Object? address = _undefined,
    Object? addressNumber = _undefined,
    Object? addressComplement = _undefined,
    Object? neighborhood = _undefined,
    Object? cityId = _undefined,
    Object? stateCode = _undefined,
    Object? postalCode = _undefined,
    Object? landlinePhone = _undefined,
    Object? mobilePhone = _undefined,
    Object? email = _undefined,
    Object? notes = _undefined,
    bool? isActive,
    DateTime? createdAt,
  }) => CustomerEntity(
        id: id ?? this.id,
        name: name ?? this.name,
        nickname: nickname == _undefined ? this.nickname : nickname as String?,
        taxId: taxId == _undefined ? this.taxId : taxId as String?,
        address: address == _undefined ? this.address : address as String?,
        addressNumber: addressNumber == _undefined ? this.addressNumber : addressNumber as String?,
        addressComplement: addressComplement == _undefined ? this.addressComplement : addressComplement as String?,
        neighborhood: neighborhood == _undefined ? this.neighborhood : neighborhood as String?,
        cityId: cityId == _undefined ? this.cityId : cityId as String?,
        stateCode: stateCode == _undefined ? this.stateCode : stateCode as String?,
        postalCode: postalCode == _undefined ? this.postalCode : postalCode as String?,
        landlinePhone: landlinePhone == _undefined ? this.landlinePhone : landlinePhone as String?,
        mobilePhone: mobilePhone == _undefined ? this.mobilePhone : mobilePhone as String?,
        email: email == _undefined ? this.email : email as String?,
        notes: notes == _undefined ? this.notes : notes as String?,
        isActive: isActive ?? this.isActive,
        createdAt: createdAt ?? this.createdAt,
      );
}
