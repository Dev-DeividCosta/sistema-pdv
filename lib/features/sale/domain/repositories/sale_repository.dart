import '../entities/sale.dart';

abstract class SaleRepository {
  Stream<List<SaleProduct>> watchActiveProducts();

  Stream<List<SaleEntity>> watchSaleHistory();

  Stream<SaleEntity> watchSaleById(String id);

  Future<SaleEntity> getSaleById(String id);

  Future<void> completeSale(SaleDraft draft);

  Future<void> updateStatus(String saleId, String status);

  Future<void> deleteSale(String saleId);
}
