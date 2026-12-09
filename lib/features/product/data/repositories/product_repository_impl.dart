import '../../domain/entities/product.dart';
import '../../domain/repositories/product_repository.dart';
import '../datasources/product_local_datasource.dart';

class ProductRepositoryImpl implements ProductRepository {
  final ProductLocalDataSource _localDataSource;

  ProductRepositoryImpl(this._localDataSource);

  @override
  Stream<List<ProductEntity>> watchProducts() =>
      _localDataSource.watchProducts().map(
            (rows) => rows.map((row) => row.toEntity()).toList(growable: false),
          );

  @override
  Future<void> saveProduct(ProductEntity product) =>
      _localDataSource.saveProduct(product);

  @override
  Future<void> deactivateProduct(String id) =>
      _localDataSource.deactivateProduct(id);
}
