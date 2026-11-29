import 'sale_status.dart';

class SaleProduct {
  final String id;
  final String nomeProduto;
  final String? codigoBarras;
  final double precoVenda;
  final int quantidadeEstoque;
  final bool ativo;

  const SaleProduct({
    required this.id,
    required this.nomeProduto,
    this.codigoBarras,
    required this.precoVenda,
    this.quantidadeEstoque = 0,
    required this.ativo,
  });

  int get precoVendaCentavos => (precoVenda * 100).round();
}

class SaleItemDraft {
  final String id;
  final String productId;
  final String productNome;
  final int quantity;
  final int unitPriceCentavos;
  final int stockAvailable;

  const SaleItemDraft({
    required this.id,
    required this.productId,
    required this.productNome,
    required this.quantity,
    required this.unitPriceCentavos,
    this.stockAvailable = 0,
  });

  int get totalCentavos => quantity * unitPriceCentavos;

  SaleItemDraft copyWith({
    String? id,
    String? productId,
    String? productNome,
    int? quantity,
    int? unitPriceCentavos,
    int? stockAvailable,
  }) {
    return SaleItemDraft(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productNome: productNome ?? this.productNome,
      quantity: quantity ?? this.quantity,
      unitPriceCentavos: unitPriceCentavos ?? this.unitPriceCentavos,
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
  final int discountCentavos;
  final int entryCentavos;
  final String? entryPaymentMethodId;
  final DateTime soldAt;
  final List<SaleItemDraft> items;

  const SaleDraft({
    this.id,
    this.customerId,
    this.employeeId,
    this.paymentMethod,
    this.installments = 1,
    this.discountCentavos = 0,
    this.entryCentavos = 0,
    this.entryPaymentMethodId,
    required this.soldAt,
    this.items = const [],
  });

  int get subtotalCentavos =>
      items.fold(0, (sum, item) => sum + item.totalCentavos);

  int get totalCentavos => subtotalCentavos - discountCentavos;
}

class SaleItem {
  final String id;
  final String saleId;
  final String productId;
  final String productNome;
  final int quantity;
  final int unitPriceCentavos;
  final int totalCentavos;

  const SaleItem({
    required this.id,
    required this.saleId,
    required this.productId,
    required this.productNome,
    required this.quantity,
    required this.unitPriceCentavos,
    required this.totalCentavos,
  });
}

class SaleEntity {
  final String id;
  final String? customerId;
  final String? employeeId;
  final String status;
  final String? paymentMethod;
  final int installments;
  final int subtotalCentavos;
  final int discountCentavos;
  final int totalCentavos;
  final int entryCentavos;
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
    required this.subtotalCentavos,
    required this.discountCentavos,
    required this.totalCentavos,
    this.entryCentavos = 0,
    required this.soldAt,
    required this.createdAt,
    this.items = const [],
  });
}
