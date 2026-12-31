import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';

import '../../../../app/database/app_database.dart';
import '../../domain/entities/payment.dart';
import '../../../sale/domain/entities/sale_status.dart';
import '../models/payment_model.dart';

class PaymentLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase _powerSyncDb;

  PaymentLocalDataSource(this._db, this._powerSyncDb);

  static const _paymentsQuery = '''
    SELECT p.id, p.sale_id, p.employee_id, p.payment_method_id,
           p.amount_cents, p.payment_status, p.payment_type,
           p.paid_at, p.created_at, pm.name AS payment_method_name
    FROM sale_payments p
    LEFT JOIN payment_methods pm ON pm.id = p.payment_method_id
    WHERE p.sale_id = ?
    ORDER BY p.paid_at DESC, p.created_at DESC
  ''';

  Stream<List<PaymentModel>> watchPayments(String saleId) {
    return _powerSyncDb
        .watch(
          _paymentsQuery,
          parameters: [saleId],
          triggerOnTables: const ['sale_payments', 'payment_methods'],
        )
        .map(_mapRows);
  }

  Future<List<PaymentModel>> getPayments(String saleId) async {
    final rows = await _powerSyncDb.getAll(_paymentsQuery, [saleId]);
    return _mapRows(rows);
  }

  List<PaymentModel> _mapRows(Iterable<Map<String, dynamic>> rows) {
    return rows
        .map(
          (row) => PaymentModel(
            id: row['id'] as String,
            saleId: row['sale_id'] as String,
            employeeId: row['employee_id'] as String?,
            paymentMethodId: row['payment_method_id'] as String?,
            paymentMethodName: row['payment_method_name'] as String?,
            amountCents: _asInt(row['amount_cents']),
            paymentStatus: PaymentStatus.normalize('${row['payment_status']}'),
            paymentType: '${row['payment_type'] ?? PaymentType.regular}',
            paidAt: DateTime.parse('${row['paid_at']}').toLocal(),
            createdAt: DateTime.parse('${row['created_at']}').toLocal(),
          ),
        )
        .toList(growable: false);
  }

  Future<PaymentModel> registerPayment(PaymentModel payment) async {
    if (payment.amountCents <= 0) {
      throw StateError('Informe um valor de pagamento maior que zero.');
    }

    final normalizedStatus = PaymentStatus.normalize(payment.paymentStatus);
    await _db.transaction(() async {
      final saleRows = await _db.customSelect(
        'SELECT total_cents, status FROM sales WHERE id = ? AND COALESCE(is_deleted, 0) = 0 LIMIT 1',
        variables: [Variable<String>(payment.saleId)],
      ).get();
      if (saleRows.isEmpty) throw StateError('Venda não encontrada.');

      final saleStatus =
          SaleStatus.normalizeValue(saleRows.first.read<String>('status'));
      if (saleStatus == SaleStatus.returned.value) {
        throw StateError('Não é possível registrar pagamento em venda devolvida.');
      }

      final total = saleRows.first.read<int>('total_cents');
      final paidRows = await _db.customSelect(
        '''
        SELECT COALESCE(SUM(amount_cents), 0) AS paid_cents
        FROM sale_payments
        WHERE sale_id = ? AND payment_status = ?
        ''',
        variables: [
          Variable<String>(payment.saleId),
          Variable<String>(PaymentStatus.completed),
        ],
      ).get();
      final paid = paidRows.first.read<int>('paid_cents');
      final remaining = total - paid;
      if (payment.amountCents > remaining) {
        throw StateError(
          'O pagamento não pode ser superior ao saldo devedor atual (${_money(remaining)}).',
        );
      }

      await _db.customInsert(
        '''
        INSERT INTO sale_payments (
          id, sale_id, employee_id, payment_method_id, amount_cents,
          payment_status, payment_type, paid_at, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        variables: [
          Variable<String>(payment.id),
          Variable<String>(payment.saleId),
          Variable<String>(payment.employeeId),
          Variable<String>(payment.paymentMethodId),
          Variable<int>(payment.amountCents),
          Variable<String>(normalizedStatus),
          Variable<String>(payment.paymentType),
          Variable<String>(payment.paidAt.toUtc().toIso8601String()),
          Variable<String>(payment.createdAt.toUtc().toIso8601String()),
        ],
      );

      if (normalizedStatus == PaymentStatus.completed && paid + payment.amountCents >= total) {
        await _db.customUpdate(
          'UPDATE sales SET status = ? WHERE id = ? AND COALESCE(is_deleted, 0) = 0',
          variables: [
            Variable<String>(SaleStatus.paid.value),
            Variable<String>(payment.saleId),
          ],
        );
      }
    });

    return PaymentModel(
      id: payment.id,
      saleId: payment.saleId,
      employeeId: payment.employeeId,
      paymentMethodId: payment.paymentMethodId,
      paymentMethodName: payment.paymentMethodName,
      amountCents: payment.amountCents,
      paymentStatus: normalizedStatus,
      paymentType: payment.paymentType,
      paidAt: payment.paidAt,
      createdAt: payment.createdAt,
    );
  }

  static int _asInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _money(int cents) =>
      'R\$ ${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')}';
}
