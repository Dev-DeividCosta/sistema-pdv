import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';

import '../../../../app/database/app_database.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../../payment/domain/entities/payment.dart';
import '../../domain/entities/sale_status.dart';
import '../models/sale_model.dart';

class SaleLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase _powerSyncDb;

  SaleLocalDataSource(this._db, this._powerSyncDb);

  static const _saleSelect = '''
    SELECT s.id, s.customer_id, s.employee_id, s.status, s.payment_method,
           s.installments, s.subtotal_cents, s.discount_cents, s.total_cents,
           COALESCE((
             SELECT SUM(p.amount_cents)
             FROM sale_payments p
             WHERE p.sale_id = s.id
               AND p.payment_type = 'down_payment'
               AND p.payment_status = 'completed'
           ), 0) AS entry_cents,
           s.sold_at, s.created_at,
           (SELECT COUNT(*) FROM sale_items si WHERE si.sale_id = s.id) AS item_count
    FROM sales s
  ''';

  Stream<List<SaleProductModel>> watchActiveProducts() {
    return _powerSyncDb
        .watch(
          '''
          SELECT id, name, barcode, sale_price, stock_quantity, is_active
          FROM products
          WHERE COALESCE(is_active, 0) <> 0
            AND COALESCE(is_deleted, 0) = 0
          ORDER BY lower(name)
          ''',
          triggerOnTables: const ['products'],
        )
        .map(
          (rows) => rows
              .map(
                (row) => SaleProductModel(
                  id: row['id'] as String,
                  name: row['name'] as String,
                  barcode: row['barcode'] as String?,
                  salePrice: _asDouble(row['sale_price']),
                  stockQuantity: _asInt(row['stock_quantity']),
                  isActive: _asBool(row['is_active']),
                ),
              )
              .toList(growable: false),
        );
  }

  Stream<List<SaleModel>> watchSaleHistory() {
    return _powerSyncDb
        .watch(
          '''$_saleSelect
          WHERE COALESCE(s.is_deleted, 0) = 0
          ORDER BY s.sold_at DESC, s.created_at DESC
          ''',
          triggerOnTables: const ['sales', 'sale_items', 'sale_payments'],
        )
        .asyncMap(_mapSaleRows);
  }

  Stream<SaleModel> watchSaleById(String id) {
    return _powerSyncDb
        .watch(
          '''$_saleSelect
          WHERE s.id = ? AND COALESCE(s.is_deleted, 0) = 0
          LIMIT 1
          ''',
          parameters: [id],
          triggerOnTables: const ['sales', 'sale_items', 'sale_payments'],
        )
        .asyncMap((rows) async {
          if (rows.isEmpty) throw StateError('Venda não encontrada.');
          return _mapSale(rows.first);
        });
  }

  Future<List<SaleModel>> getSaleHistory() async {
    final rows = await _powerSyncDb.getAll('''
      $_saleSelect
      WHERE COALESCE(s.is_deleted, 0) = 0
      ORDER BY s.sold_at DESC, s.created_at DESC
    ''');
    return _mapSaleRows(rows);
  }

  Future<SaleModel> getSaleById(String id) async {
    final rows = await _powerSyncDb.getAll(
      '''$_saleSelect
      WHERE s.id = ? AND COALESCE(s.is_deleted, 0) = 0
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) throw StateError('Venda não encontrada.');
    return _mapSale(rows.first);
  }

  Future<List<SaleModel>> _mapSaleRows(Iterable<Map<String, dynamic>> rows) async {
    final sales = <SaleModel>[];
    for (final row in rows) {
      sales.add(await _mapSale(row));
    }
    return sales;
  }

  Future<SaleModel> _mapSale(Map<String, dynamic> row) async {
    final id = row['id'] as String;
    return SaleModel(
      id: id,
      customerId: row['customer_id'] as String?,
      employeeId: row['employee_id'] as String?,
      status: SaleStatus.normalizeValue('${row['status']}'),
      paymentMethod: row['payment_method'] as String?,
      installments: _asInt(row['installments']),
      subtotalCents: _asInt(row['subtotal_cents']),
      discountCents: _asInt(row['discount_cents']),
      totalCents: _asInt(row['total_cents']),
      entryCents: _asInt(row['entry_cents']),
      soldAt: DateTime.parse('${row['sold_at']}').toLocal(),
      createdAt: DateTime.parse('${row['created_at']}').toLocal(),
      items: await _getSaleItems(id),
    );
  }

  Future<List<SaleItemModel>> _getSaleItems(String saleId) async {
    final rows = await _powerSyncDb.getAll(
      '''
      SELECT id, sale_id, product_id, product_name, quantity,
             unit_price_cents, total_cents
      FROM sale_items
      WHERE sale_id = ?
      ORDER BY line_number, id
      ''',
      [saleId],
    );

    return rows
        .map(
          (row) => SaleItemModel(
            id: row['id'] as String,
            saleId: row['sale_id'] as String,
            productId: row['product_id'] as String,
            productName: row['product_name'] as String,
            quantity: _asInt(row['quantity']),
            unitPriceCents: _asInt(row['unit_price_cents']),
            totalCents: _asInt(row['total_cents']),
          ),
        )
        .toList(growable: false);
  }

  Future<void> completeSale(SaleModel sale) async {
    await _db.transaction(() async {
      await _db.customInsert(
        '''
        INSERT INTO sales (
          id, customer_id, employee_id, status, payment_method, installments,
          subtotal_cents, discount_cents, total_cents, sold_at, created_at, is_deleted
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)
        ''',
        variables: [
          Variable<String>(sale.id),
          Variable<String>(sale.customerId),
          Variable<String>(sale.employeeId),
          Variable<String>(sale.status),
          Variable<String>(sale.paymentMethod),
          Variable<int>(sale.installments),
          Variable<int>(sale.subtotalCents),
          Variable<int>(sale.discountCents),
          Variable<int>(sale.totalCents),
          Variable<String>(sale.soldAt.toUtc().toIso8601String()),
          Variable<String>(sale.createdAt.toUtc().toIso8601String()),
        ],
      );

      for (var index = 0; index < sale.items.length; index++) {
        final item = sale.items[index];
        final product = await (_db.select(_db.products)
              ..where((table) => table.id.equals(item.productId)))
            .getSingleOrNull();

        if (product == null) {
          throw Exception(
            'Produto não encontrado para a venda: ${item.productName} '
            '(ID: ${item.productId}).',
          );
        }
        if (product.stockQuantity < item.quantity) {
          throw Exception(
            'Estoque insuficiente para o produto ${item.productName}. '
            'Disponível: ${product.stockQuantity}; solicitado: ${item.quantity}.',
          );
        }

        await (_db.update(_db.products)
              ..where((table) => table.id.equals(item.productId)))
            .write(
          ProductsCompanion(
            stockQuantity: Value(product.stockQuantity - item.quantity),
            updatedAt: Value(DateTime.now()),
          ),
        );

        await _db.customInsert(
          '''
          INSERT INTO sale_items (
            id, sale_id, product_id, product_name, quantity, line_number,
            unit_price_cents, total_cents
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable<String>(item.id),
            Variable<String>(item.saleId),
            Variable<String>(item.productId),
            Variable<String>(item.productName),
            Variable<int>(item.quantity),
            Variable<int>(index),
            Variable<int>(item.unitPriceCents),
            Variable<int>(item.totalCents),
          ],
        );
      }

      if (sale.entryCents > 0) {
        await _db.customInsert(
          '''
          INSERT INTO sale_payments (
            id, sale_id, employee_id, payment_method_id, amount_cents,
            payment_status, payment_type, paid_at, created_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable<String>(generateUuidV4()),
            Variable<String>(sale.id),
            Variable<String>(sale.employeeId),
            Variable<String>(sale.entryPaymentMethodId),
            Variable<int>(sale.entryCents),
            Variable<String>(PaymentStatus.completed),
            Variable<String>(PaymentType.downPayment),
            Variable<String>(sale.soldAt.toUtc().toIso8601String()),
            Variable<String>(sale.createdAt.toUtc().toIso8601String()),
          ],
        );
      }
    });
  }

  Future<void> updateStatus(String saleId, String status) async {
    final requested = SaleStatus.fromValue(status);
    final providedSaleId = saleId.trim();
    await _db.transaction(() async {
      var saleRows = await _db.customSelect(
        '''
        SELECT id, status, total_cents
        FROM sales
        WHERE lower(id) = lower(?) AND COALESCE(is_deleted, 0) = 0
        LIMIT 2
        ''',
        variables: [Variable<String>(providedSaleId)],
      ).get();
      if (saleRows.isEmpty && providedSaleId.length == 8) {
        saleRows = await _db.customSelect(
          '''
          SELECT id, status, total_cents
          FROM sales
          WHERE lower(substr(id, -8)) = lower(?)
            AND COALESCE(is_deleted, 0) = 0
          LIMIT 2
          ''',
          variables: [Variable<String>(providedSaleId)],
        ).get();
        if (saleRows.length > 1) {
          throw StateError(
            'O código curto corresponde a mais de uma venda. Use o ID completo.',
          );
        }
      }
      if (saleRows.isEmpty) {
        throw StateError(
          'Venda não encontrada na base local sincronizada. Verifique a sincronização e tente novamente.',
        );
      }

      final resolvedSaleId = saleRows.first.read<String>('id');
      final currentStatus = saleRows.first.read<String>('status');
      if (currentStatus == SaleStatus.returned.value) {
        if (requested != SaleStatus.returned) {
          throw StateError('Uma venda devolvida não pode voltar a outro status.');
        }
        return;
      }

      if (requested == SaleStatus.paid) {
        final total = saleRows.first.read<int>('total_cents');
        final rows = await _db.customSelect(
          '''
          SELECT COALESCE(SUM(amount_cents), 0) AS paid_cents
          FROM sale_payments
          WHERE sale_id = ? AND payment_status = ?
          ''',
          variables: [
            Variable<String>(resolvedSaleId),
            Variable<String>(PaymentStatus.completed),
          ],
        ).get();
        final paid = rows.first.read<int>('paid_cents');
        if (paid < total) {
          throw StateError(
            'A venda só pode receber o status “Totalmente pago” após a quitação efetiva do pagamento.',
          );
        }
      }

      await _db.customUpdate(
        'UPDATE sales SET status = ? WHERE id = ? AND COALESCE(is_deleted, 0) = 0',
        variables: [
          Variable<String>(requested.value),
          Variable<String>(resolvedSaleId),
        ],
      );

      final updatedRows = await _db.customSelect(
        'SELECT status FROM sales WHERE id = ? AND COALESCE(is_deleted, 0) = 0 LIMIT 1',
        variables: [Variable<String>(resolvedSaleId)],
      ).get();
      if (updatedRows.isEmpty ||
          updatedRows.first.read<String>('status') != requested.value) {
        throw StateError(
          'A venda foi localizada, mas o novo status não foi confirmado na base local sincronizada.',
        );
      }

      if (requested == SaleStatus.returned) {
        await _restoreSaleStock(resolvedSaleId);
      }
    });
  }

  Future<void> _restoreSaleStock(String saleId) async {
    final items = await _db.customSelect(
      '''
      SELECT product_id, SUM(quantity) AS quantity
      FROM sale_items
      WHERE sale_id = ?
      GROUP BY product_id
      ''',
      variables: [Variable<String>(saleId)],
    ).get();

    for (final item in items) {
      final productId = item.read<String>('product_id');
      final quantity = item.read<int>('quantity');
      final product = await (_db.select(_db.products)
            ..where((table) => table.id.equals(productId)))
          .getSingleOrNull();
      if (product == null) continue;

      await (_db.update(_db.products)
            ..where((table) => table.id.equals(productId)))
          .write(
        ProductsCompanion(
          stockQuantity: Value(product.stockQuantity + quantity),
          updatedAt: Value(DateTime.now()),
        ),
      );
    }
  }

  Future<void> deleteSale(String saleId) async {
    await _db.transaction(() async {
      final saleRows = await _db.customSelect(
        'SELECT id, status FROM sales WHERE id = ? AND COALESCE(is_deleted, 0) = 0 LIMIT 1',
        variables: [Variable<String>(saleId)],
      ).get();
      if (saleRows.isEmpty) throw StateError('Venda não encontrada ou já excluída.');

      final stockWasRestored =
          saleRows.first.read<String>('status') == SaleStatus.returned.value;
      if (!stockWasRestored) {
        await _restoreSaleStock(saleId);
      }

      await _db.customUpdate(
        'UPDATE sales SET is_deleted = 1 WHERE id = ? AND COALESCE(is_deleted, 0) = 0',
        variables: [Variable<String>(saleId)],
      );
    });
  }

  static int _asInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static bool _asBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value?.toString().toLowerCase();
    return text == 'true' || text == '1' || text == 't';
  }
}
