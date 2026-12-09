import '../entities/product.dart';
import '../repositories/product_repository.dart';

class SaveProductUseCase {
  final ProductRepository _repository;

  SaveProductUseCase(this._repository);

  Future<void> call(ProductEntity product) {
    if (product.name.trim().isEmpty) {
      throw Exception('O nome do produto é obrigatório.');
    }

    if (product.costPrice < 0 || product.salePrice < 0) {
      throw Exception('Os preços não podem ser negativos.');
    }

    if (product.stockQuantity < 0 || product.minimumStock < 0) {
      throw Exception('As quantidades não podem ser negativas.');
    }

    return _repository.saveProduct(product);
  }
}