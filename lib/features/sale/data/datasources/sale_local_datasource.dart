import 'dart:async';

import 'package:drift/drift.dart';

import '../../../../app/database/app_database.dart';
import '../../../payment/domain/entities/payment.dart';
import '../models/sale_model.dart';
import '../../domain/entities/sale_status.dart';

class SaleLocalDataSource {
  final AppDatabase _db;
  final StreamController<void> _saleChanges =
      StreamController<void>.broadcast();

  SaleLocalDataSource(this._db);

  Stream<List<SaleProductModel>> watchActiveProducts() {
    return (_db.select(_db.products)
          ..where((table) => table.ativo.equals(true))
          ..orderBy([
            (table) => OrderingTerm(expression: table.nomeProduto),
          ]))
        .watch()
        .map(
          (rows) => rows
              .map(
                (row) => SaleProductModel(
                  id: row.id,
                  nomeProduto: row.nomeProduto,
                  codigoBarras: row.codigoBarras,
                  precoVenda: row.precoVenda,
                  quantidadeEstoque: row.quantidadeEstoque,
                  ativo: row.ativo,
                ),
              )
              .toList(growable: false),
        );
  }

  Stream<List<SaleModel>> watchSaleHistory() async* {
    await _db.ensureSalesTables();
    yield await getSaleHistory();
    yield* _saleChanges.stream.asyncMap((_) => getSaleHistory());
  }

  Future<List<SaleModel>> getSaleHistory() async {
    await _db.ensureSalesTables();
    final rows = await _db
        .customSelect(
          '''
          SELECT sales.id, sales.customer_id, sales.employee_id, sales.status,
                 sales.payment_method, sales.installments, sales.subtotal_centavos,
                 sales.discount_centavos, sales.total_centavos,
                 COALESCE((
                   SELECT SUM(p.amount_centavos)
                   FROM sale_payments p
                   WHERE p.sale_id = sales.id
                     AND p.id LIKE 'entry-%'
                     AND p.payment_status = 'pagamento_concluido'
                 ), 0) AS entry_centavos,
                 sales.sold_at, sales.created_at
          FROM sales
          WHERE sales.is_deleted = 0
          ORDER BY sales.sold_at DESC, sales.created_at DESC
          ''',
        )
        .get();

    final sales = <SaleModel>[];
    for (final row in rows) {
      final saleId = row.read<String>('id');
      sales.add(
        SaleModel(
          id: saleId,
          customerId: row.readNullable<String>('customer_id'),
          employeeId: row.readNullable<String>('employee_id'),
          status: SaleStatus.normalizeValue(row.read<String>('status')),
          paymentMethod: row.readNullable<String>('payment_method'),
          installments: row.read<int>('installments'),
          subtotalCentavos: row.read<int>('subtotal_centavos'),
          discountCentavos: row.read<int>('discount_centavos'),
          totalCentavos: row.read<int>('total_centavos'),
          entryCentavos: row.read<int>('entry_centavos'),
          soldAt: DateTime.parse(row.read<String>('sold_at')).toLocal(),
          createdAt: DateTime.parse(row.read<String>('created_at')).toLocal(),
          items: await _getSaleItems(saleId),
        ),
      );
    }
    return sales;
  }

  Future<SaleModel> getSaleById(String id) async {
    await _db.ensureSalesTables();
    final rows = await _db
        .customSelect(
          '''
          SELECT sales.id, sales.customer_id, sales.employee_id, sales.status,
                 sales.payment_method, sales.installments, sales.subtotal_centavos,
                 sales.discount_centavos, sales.total_centavos,
                 COALESCE((
                   SELECT SUM(p.amount_centavos)
                   FROM sale_payments p
                   WHERE p.sale_id = sales.id
                     AND p.id LIKE 'entry-%'
                     AND p.payment_status = 'pagamento_concluido'
                 ), 0) AS entry_centavos,
                 sales.sold_at, sales.created_at
          FROM sales
          WHERE sales.id = ? AND sales.is_deleted = 0
          LIMIT 1
          ''',
          variables: [Variable<String>(id)],
        )
        .get();

    if (rows.isEmpty) {
      throw Exception('Venda não encontrada.');
    }

    final row = rows.first;
    return SaleModel(
      id: row.read<String>('id'),
      customerId: row.readNullable<String>('customer_id'),
      employeeId: row.readNullable<String>('employee_id'),
      status: SaleStatus.normalizeValue(row.read<String>('status')),
      paymentMethod: row.readNullable<String>('payment_method'),
      installments: row.read<int>('installments'),
      subtotalCentavos: row.read<int>('subtotal_centavos'),
      discountCentavos: row.read<int>('discount_centavos'),
      totalCentavos: row.read<int>('total_centavos'),
      entryCentavos: row.read<int>('entry_centavos'),
      soldAt: DateTime.parse(row.read<String>('sold_at')).toLocal(),
      createdAt: DateTime.parse(row.read<String>('created_at')).toLocal(),
      items: await _getSaleItems(id),
    );
  }

  Future<List<SaleItemModel>> _getSaleItems(String saleId) async {
    final rows = await _db
        .customSelect(
          '''
          SELECT id, sale_id, product_id, product_nome, quantity,
                 unit_price_centavos, total_centavos
          FROM sale_items
          WHERE sale_id = ?
          ORDER BY rowid
          ''',
          variables: [Variable<String>(saleId)],
        )
        .get();

    return rows
        .map(
          (row) => SaleItemModel(
            id: row.read<String>('id'),
            saleId: row.read<String>('sale_id'),
            productId: row.read<String>('product_id'),
            productNome: row.read<String>('product_nome'),
            quantity: row.read<int>('quantity'),
            unitPriceCentavos: row.read<int>('unit_price_centavos'),
            totalCentavos: row.read<int>('total_centavos'),
          ),
        )
        .toList(growable: false);
  }

  Future<void> completeSale(SaleModel sale) async {
    await _db.ensureSalesTables();
    await _db.transaction(() async {
      await _db.customInsert(
        '''
        INSERT INTO sales (
          id, customer_id, employee_id, status, installments, subtotal_centavos,
          discount_centavos, total_centavos, sold_at, created_at, is_deleted
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)
        ''',
        variables: [
          Variable<String>(sale.id),
          Variable<String>(sale.customerId),
          Variable<String>(sale.employeeId),
          Variable<String>(sale.status),
          Variable<int>(sale.installments),
          Variable<int>(sale.subtotalCentavos),
          Variable<int>(sale.discountCentavos),
          Variable<int>(sale.totalCentavos),
          Variable<String>(sale.soldAt.toUtc().toIso8601String()),
          Variable<String>(sale.createdAt.toUtc().toIso8601String()),
        ],
      );

      for (final item in sale.items) {
        final product = await (_db.select(_db.products)
              ..where((table) => table.id.equals(item.productId)))
            .getSingleOrNull();

        if (product == null) {
          throw Exception(
            'Produto não encontrado para a venda: ${item.productNome} '
            '(ID: ${item.productId}).',
          );
        }

        if (product.quantidadeEstoque < item.quantity) {
          throw Exception(
            'Estoque insuficiente para o produto ${item.productNome}. '
            'Disponível: ${product.quantidadeEstoque}; solicitado: ${item.quantity}.',
          );
        }

        await (_db.update(_db.products)
              ..where((table) => table.id.equals(item.productId)))
            .write(
          ProductsCompanion(
            quantidadeEstoque: Value(
              product.quantidadeEstoque - item.quantity,
            ),
            updatedAt: Value(DateTime.now()),
          ),
        );

        await _db.customInsert(
          '''
          INSERT INTO sale_items (
            id, sale_id, product_id, product_nome, quantity,
            unit_price_centavos, total_centavos
          ) VALUES (?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable<String>(item.id),
            Variable<String>(item.saleId),
            Variable<String>(item.productId),
            Variable<String>(item.productNome),
            Variable<int>(item.quantity),
            Variable<int>(item.unitPriceCentavos),
            Variable<int>(item.totalCentavos),
          ],
        );
      }

      if (sale.entryCentavos > 0) {
        await _db.customInsert(
          '''
          INSERT INTO sale_payments (
            id, sale_id, employee_id, amount_centavos, payment_status,
            payment_method_id, paid_at, created_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable<String>('entry-${sale.id}'),
            Variable<String>(sale.id),
            Variable<String>(sale.employeeId),
            Variable<int>(sale.entryCentavos),
            Variable<String>(PaymentStatus.completed),
            Variable<String>(sale.entryPaymentMethodId),
            Variable<String>(sale.soldAt.toUtc().toIso8601String()),
            Variable<String>(sale.createdAt.toUtc().toIso8601String()),
          ],
        );
      }
    });

    _saleChanges.add(null);
  }

  Future<void> updateStatus(String saleId, String status) async {
    await _db.ensureSalesTables();
    final requested = SaleStatus.fromValue(status);
    if (requested == SaleStatus.paid) {
      final rows = await _db.customSelect(
        '''SELECT s.total_centavos,
                  COALESCE(SUM(CASE WHEN p.payment_status = ? THEN p.amount_centavos ELSE 0 END), 0) AS paid_centavos
           FROM sales s LEFT JOIN sale_payments p ON p.sale_id = s.id
           WHERE s.id = ? AND s.is_deleted = 0 GROUP BY s.id''',
        variables: [
          Variable<String>('pagamento_concluido'),
          Variable<String>(saleId),
        ],
      ).get();
      if (rows.isEmpty) throw Exception('Venda não encontrada.');
      final total = rows.first.read<int>('total_centavos');
      final paid = rows.first.read<int>('paid_centavos');
      if (paid < total) {
        throw Exception('A venda só pode receber o status “Totalmente pago” após a quitação efetiva do pagamento.');
      }
    }
    await _db.customStatement(
      'UPDATE sales SET status = ? WHERE id = ? AND is_deleted = 0',
      [requested.value, saleId],
    );
    final exists = await _db.customSelect(
      'SELECT id FROM sales WHERE id = ? AND is_deleted = 0',
      variables: [Variable<String>(saleId)],
    ).get();
    final updated = exists.length;
    if (updated == 0) throw Exception('Venda não encontrada.');
    _saleChanges.add(null);
  }

  Future<void> deleteSale(String saleId) async {
    await _db.ensureSalesTables();

    await _db.transaction(() async {
      final saleRows = await _db.customSelect(
        'SELECT id FROM sales WHERE id = ? AND is_deleted = 0 LIMIT 1',
        variables: [Variable<String>(saleId)],
      ).get();
      if (saleRows.isEmpty) {
        throw Exception('Venda não encontrada ou já excluída.');
      }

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

        // O produto pode ter sido removido do cadastro depois da venda.
        if (product == null) continue;

        await (_db.update(_db.products)
              ..where((table) => table.id.equals(productId)))
            .write(
          ProductsCompanion(
            quantidadeEstoque: Value(product.quantidadeEstoque + quantity),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }

      await _db.customStatement(
        'UPDATE sales SET is_deleted = 1 WHERE id = ? AND is_deleted = 0',
        [saleId],
      );
    });

    _saleChanges.add(null);
  }

  Future<void> dispose() async {
    await _saleChanges.close();
  }
}
