class ProductEntity {
  final String id;
  final String? barcode;
  final String name;
  final double costPrice;
  final double salePrice;
  final int stockQuantity;
  final bool isActive;
  final String? description;
  final int minimumStock;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ProductEntity({
    required this.id,
    this.barcode,
    required this.name,
    required this.costPrice,
    required this.salePrice,
    this.stockQuantity = 0,
    this.isActive = true,
    this.description,
    this.minimumStock = 0,
    required this.createdAt,
    required this.updatedAt,
  });
}
