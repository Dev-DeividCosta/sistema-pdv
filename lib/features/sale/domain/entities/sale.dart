import 'sale_status.dart';

class SaleProduct {
  final String id;
  final String name;
  final String? barcode;
  final double salePrice;
  final int stockQuantity;
  final bool isActive;

  const SaleProduct({
    required this.id,
    required this.name,
    this.barcode,
    required this.salePrice,
    this.stockQuantity = 0,
    required this.isActive,
  });

  int get salePriceCents => (salePrice * 100).round();
}

class SaleItemDraft {
  final String id;
  final String productId;
  final String productName;
  final int quantity;
  final int unitPriceCents;
  final int stockAvailable;

  const SaleItemDraft({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPriceCents,
    this.stockAvailable = 0,
  });

  int get totalCents => quantity * unitPriceCents;

  SaleItemDraft copyWith({
    String? id,
    String? productId,
    String? productName,
    int? quantity,
    int? unitPriceCents,
    int? stockAvailable,
  }) {
    return SaleItemDraft(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      unitPriceCents: unitPriceCents ?? this.unitPriceCents,
      stockAvailable: stockAvailable ?? this.stockAvailable,
    );
  }
}

class SaleDraft {
  final String? id;
  final String? customerId;
  final String? employeeId;
  final String? paymentMethod;
  final int installments;
  final int discountCents;
  final int entryCents;
  final String? entryPaymentMethodId;
  final DateTime soldAt;
  final List<SaleItemDraft> items;

  const SaleDraft({
    this.id,
    this.customerId,
    this.employeeId,
    this.paymentMethod,
    this.installments = 1,
    this.discountCents = 0,
    this.entryCents = 0,
    this.entryPaymentMethodId,
    required this.soldAt,
    this.items = const [],
  });

  int get subtotalCents =>
      items.fold(0, (sum, item) => sum + item.totalCents);

  int get totalCents => subtotalCents - discountCents;
}

class SaleItem {
  final String id;
  final String saleId;
  final String productId;
  final String productName;
  final int quantity;
  final int unitPriceCents;
  final int totalCents;

  const SaleItem({
    required this.id,
    required this.saleId,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPriceCents,
    required this.totalCents,
  });
}

class SaleEntity {
  final String id;
  final String? customerId;
  final String? employeeId;
  final String status;
  final String? paymentMethod;
  final int installments;
  final int subtotalCents;
  final int discountCents;
  final int totalCents;
  final int entryCents;
  final DateTime soldAt;
  final DateTime createdAt;
  final List<SaleItem> items;

  SaleStatus get saleStatus => status.saleStatus;

  const SaleEntity({
    required this.id,
    this.customerId,
    this.employeeId,
    required this.status,
    this.paymentMethod,
    required this.installments,
    required this.subtotalCents,
    required this.discountCents,
    required this.totalCents,
    this.entryCents = 0,
    required this.soldAt,
    required this.createdAt,
    this.items = const [],
  });
}
