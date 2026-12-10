import '../../../../app/database/app_database.dart' as db;
import '../../domain/entities/customer.dart';

/// Mapeia a linha Drift usada por features locais, como itinerários.
extension CustomerModelMapper on db.Customer {
  CustomerEntity toEntity() => CustomerEntity(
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

class CustomerModel {
  const CustomerModel._();

  /// Converte uma linha consultada diretamente pelo PowerSync.
  static CustomerEntity fromRow(Map<String, dynamic> row) => CustomerEntity(
        id: row['id'] as String,
        name: row['name'] as String? ?? '',
        nickname: row['nickname'] as String?,
        taxId: row['tax_id'] as String?,
        address: row['address'] as String?,
        addressNumber: row['address_number'] as String?,
        addressComplement: row['address_complement'] as String?,
        neighborhood: row['neighborhood'] as String?,
        cityId: row['city_id'] as String?,
        stateCode: row['state_code'] as String?,
        postalCode: row['postal_code'] as String?,
        landlinePhone: row['landline_phone'] as String?,
        mobilePhone: row['mobile_phone'] as String?,
        email: row['email'] as String?,
        notes: row['notes'] as String?,
        isActive: _asBool(row['is_active'], fallback: true),
        createdAt: _parseDate(row['created_at']),
      );

  static bool _asBool(Object? value, {required bool fallback}) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.toLowerCase();
      if (normalized == 'true' || normalized == '1') return true;
      if (normalized == 'false' || normalized == '0') return false;
    }
    return fallback;
  }

  static DateTime _parseDate(Object? value) {
    if (value is DateTime) return value.toUtc();
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(
        (value * 1000).round(),
        isUtc: true,
      );
    }
    return DateTime.parse(value.toString()).toUtc();
  }
}
