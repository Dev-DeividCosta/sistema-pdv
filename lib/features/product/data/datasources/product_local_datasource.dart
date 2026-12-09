import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';

import '../../../../app/database/app_database.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../domain/entities/product.dart';
import '../models/product_model.dart';

class ProductLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase _powerSyncDb;

  ProductLocalDataSource(this._db, this._powerSyncDb);

  Stream<List<ProductModel>> watchProducts() => _powerSyncDb
      .watch('''
        SELECT id, barcode, name, cost_price, sale_price, stock_quantity,
               is_active, description, minimum_stock, created_at, updated_at
        FROM products
        WHERE COALESCE(is_deleted, 0) = 0
        ORDER BY lower(name)
      ''')
      .map((rows) => rows.map(ProductModel.fromRow).toList(growable: false));

  Future<List<ProductModel>> getProducts() async {
    final rows = await _powerSyncDb.getAll('''
      SELECT id, barcode, name, cost_price, sale_price, stock_quantity,
             is_active, description, minimum_stock, created_at, updated_at
      FROM products
      WHERE COALESCE(is_deleted, 0) = 0
      ORDER BY lower(name)
    ''');
    return rows.map(ProductModel.fromRow).toList(growable: false);
  }

  Future<void> saveProduct(ProductEntity product) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final productId = isUuid(product.id) ? product.id : generateUuidV4();
    await _db.customInsert(
      '''
      INSERT OR REPLACE INTO products (
        id, barcode, name, cost_price, sale_price, stock_quantity,
        is_active, description, minimum_stock, is_deleted, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)
      ''',
      variables: [
        Variable<String>(productId),
        Variable<String>(product.barcode),
        Variable<String>(product.name.trim()),
        Variable<double>(product.costPrice),
        Variable<double>(product.salePrice),
        Variable<int>(product.stockQuantity),
        Variable<int>(product.isActive ? 1 : 0),
        Variable<String>(product.description),
        Variable<int>(product.minimumStock),
        Variable<String>(product.createdAt.toUtc().toIso8601String()),
        Variable<String>(now),
      ],
    );
    if (productId != product.id) {
      await _db.customStatement(
        'DELETE FROM products WHERE id = ?',
        [product.id],
      );
    }
  }

  Future<void> deactivateProduct(String id) async {
    await _db.customUpdate(
      'UPDATE products SET is_active = 0, updated_at = ? WHERE id = ?',
      variables: [
        Variable<String>(DateTime.now().toUtc().toIso8601String()),
        Variable<String>(id),
      ],
    );
  }
}
