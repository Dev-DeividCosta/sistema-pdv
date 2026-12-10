import '../../domain/entities/sale.dart';
import '../../domain/repositories/sale_repository.dart';
import '../datasources/sale_local_datasource.dart';
import '../models/sale_model.dart';

class SaleRepositoryImpl implements SaleRepository {
  final SaleLocalDataSource _localDataSource;

  SaleRepositoryImpl(this._localDataSource);

  @override
  Stream<List<SaleProduct>> watchActiveProducts() {
    return _localDataSource
        .watchActiveProducts()
        .map((rows) => rows.map((row) => row.toEntity()).toList());
  }

  @override
  Stream<List<SaleEntity>> watchSaleHistory() {
    return _localDataSource
        .watchSaleHistory()
        .map((rows) => rows.map((row) => row.toEntity()).toList());
  }

  @override
  Stream<SaleEntity> watchSaleById(String id) {
    return _localDataSource.watchSaleById(id).map((sale) => sale.toEntity());
  }

  @override
  Future<SaleEntity> getSaleById(String id) async {
    final sale = await _localDataSource.getSaleById(id);
    return sale.toEntity();
  }

  @override
  Future<void> completeSale(SaleDraft draft) {
    return _localDataSource.completeSale(SaleModel.fromDraft(draft));
  }

  @override
  Future<void> updateStatus(String saleId, String status) =>
      _localDataSource.updateStatus(saleId, status);

  @override
  Future<void> deleteSale(String saleId) => _localDataSource.deleteSale(saleId);
}
