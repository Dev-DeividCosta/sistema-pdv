import '../../../../app/database/app_database.dart' as db;
import '../../domain/entities/customer.dart';

extension CustomerModelMapper on db.Customer {
  CustomerEntity toEntity() {
    return CustomerEntity(
      id: id,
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
      createdAt: createdAt,
    );
  }
}