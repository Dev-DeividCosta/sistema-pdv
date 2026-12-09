import '../../domain/entities/product.dart';

class ProductModel {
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

  const ProductModel({
    required this.id,
    this.barcode,
    required this.name,
    required this.costPrice,
    required this.salePrice,
    required this.stockQuantity,
    required this.isActive,
    this.description,
    required this.minimumStock,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ProductModel.fromRow(Map<String, dynamic> row) => ProductModel(
        id: row['id'] as String,
        barcode: row['barcode'] as String?,
        name: row['name'] as String,
        costPrice: (row['cost_price'] as num).toDouble(),
        salePrice: (row['sale_price'] as num).toDouble(),
        stockQuantity: (row['stock_quantity'] as num? ?? 0).toInt(),
        isActive: (row['is_active'] as num? ?? 1) != 0,
        description: row['description'] as String?,
        minimumStock: (row['minimum_stock'] as num? ?? 0).toInt(),
        createdAt: _parseDate(row['created_at']),
        updatedAt: _parseDate(row['updated_at']),
      );

  ProductEntity toEntity() => ProductEntity(
        id: id,
        barcode: barcode,
        name: name,
        costPrice: costPrice,
        salePrice: salePrice,
        stockQuantity: stockQuantity,
        isActive: isActive,
        description: description,
        minimumStock: minimumStock,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  static DateTime _parseDate(Object? value) {
    if (value is DateTime) return value.toUtc();
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch((value * 1000).round(), isUtc: true);
    }
    return DateTime.parse(value.toString()).toUtc();
  }
}
