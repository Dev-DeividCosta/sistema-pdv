import '../../domain/entities/sale.dart';
import '../../domain/entities/sale_status.dart';
import '../../../../core/utils/uuid_generator.dart';

class SaleItemModel {
  final String id;
  final String saleId;
  final String productId;
  final String productName;
  final int quantity;
  final int unitPriceCents;
  final int totalCents;

  const SaleItemModel({
    required this.id,
    required this.saleId,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPriceCents,
    required this.totalCents,
  });

  factory SaleItemModel.fromDraft(String saleId, SaleItemDraft item) {
    return SaleItemModel(
      id: item.id,
      saleId: saleId,
      productId: item.productId,
      productName: item.productName,
      quantity: item.quantity,
      unitPriceCents: item.unitPriceCents,
      totalCents: item.totalCents,
    );
  }

  SaleItem toEntity() {
    return SaleItem(
      id: id,
      saleId: saleId,
      productId: productId,
      productName: productName,
      quantity: quantity,
      unitPriceCents: unitPriceCents,
      totalCents: totalCents,
    );
  }
}

class SaleModel {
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
  final String? entryPaymentMethodId;
  final DateTime soldAt;
  final DateTime createdAt;
  final List<SaleItemModel> items;

  const SaleModel({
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
    this.entryPaymentMethodId,
    required this.soldAt,
    required this.createdAt,
    this.items = const [],
  });

  factory SaleModel.fromDraft(SaleDraft draft) {
    final saleId = draft.id ?? generateUuidV4();
    return SaleModel(
      id: saleId,
      customerId: draft.customerId,
      employeeId: draft.employeeId,
      status: draft.totalCents > 0 &&
              draft.entryCents >= draft.totalCents
          ? SaleStatus.paid.value
          : SaleStatus.pending.value,
      paymentMethod: draft.paymentMethod,
      installments: draft.installments,
      subtotalCents: draft.subtotalCents,
      discountCents: draft.discountCents,
      totalCents: draft.totalCents,
      entryCents: draft.entryCents,
      entryPaymentMethodId: draft.entryPaymentMethodId,
      soldAt: draft.soldAt,
      createdAt: DateTime.now().toUtc(),
      items: [
        for (final item in draft.items) SaleItemModel.fromDraft(saleId, item),
      ],
    );
  }

  SaleEntity toEntity() {
    return SaleEntity(
      id: id,
      customerId: customerId,
      employeeId: employeeId,
      status: SaleStatus.normalizeValue(status),
      paymentMethod: paymentMethod,
      installments: installments,
      subtotalCents: subtotalCents,
      discountCents: discountCents,
      totalCents: totalCents,
      entryCents: entryCents,
      soldAt: soldAt,
      createdAt: createdAt,
      items: items.map((item) => item.toEntity()).toList(growable: false),
    );
  }
}

class SaleProductModel {
  final String id;
  final String name;
  final String? barcode;
  final double salePrice;
  final int stockQuantity;
  final bool isActive;

  const SaleProductModel({
    required this.id,
    required this.name,
    this.barcode,
    required this.salePrice,
    this.stockQuantity = 0,
    required this.isActive,
  });

  SaleProduct toEntity() {
    return SaleProduct(
      id: id,
      name: name,
      barcode: barcode,
      salePrice: salePrice,
      stockQuantity: stockQuantity,
      isActive: isActive,
    );
  }
}
