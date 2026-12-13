import 'package:drift/drift.dart';

import '../../../../app/database/app_database.dart';
import '../../../employee/domain/entities/employee.dart';
import '../models/financial_city_model.dart';
import '../models/financial_employee_model.dart';
import '../models/financial_entry_model.dart';
import '../../domain/entities/financial_entry.dart';
import '../../domain/entities/financial_query.dart';

class FinancialLocalDataSource {
  final AppDatabase _db;

  FinancialLocalDataSource(this._db);

  Future<List<FinancialCityModel>> getCities() async {
    final rows = await _db.customSelect('''
      SELECT id, name, state
      FROM cities
      WHERE is_deleted = 0
      ORDER BY name COLLATE NOCASE, state COLLATE NOCASE
    ''').get();

    return rows
        .map((row) => FinancialCityModel(
              id: row.read<String>('id'),
              name: row.read<String>('name'),
              state: row.read<String>('state'),
            ))
        .toList(growable: false);
  }

  Future<List<DateTime>> getSaleMonths() async {
    await _db.ensureSalesTables();
    final rows = await _db.customSelect('''
      SELECT sold_at
      FROM sales
      WHERE is_deleted = 0
      ORDER BY sold_at DESC
    ''').get();

    final months = <String, DateTime>{};
    for (final row in rows) {
      final soldAt = DateTime.parse(row.read<String>('sold_at')).toLocal();
      final key = '${soldAt.year}-${soldAt.month.toString().padLeft(2, '0')}';
      months.putIfAbsent(key, () => DateTime(soldAt.year, soldAt.month));
    }

    final result = months.values.toList()
      ..sort((a, b) => b.compareTo(a));
    return result;
  }

  Future<List<FinancialEmployeeModel>> getEmployees() async {
    await _db.ensureEmployeesTable();
    final rows = await _db.customSelect('''
      SELECT id, name, role
      FROM employees
      WHERE is_deleted = 0 AND is_active = 1
      ORDER BY lower(name)
    ''').get();

    return rows
        .map((row) => FinancialEmployeeModel(
              id: row.read<String>('id'),
              name: row.read<String>('name'),
              type: EmployeeRole.label(row.read<String>('role')),
            ))
        .toList(growable: false);
  }

  Future<int> getCollectedCents(FinancialQuery query) async {
    await _db.ensureSalesTables();
    final start = query.startDate.toLocal();
    final endExclusive = DateTime(query.endDate.year, query.endDate.month, query.endDate.day + 1);
    final cityFilter = _cityFilter(query, 'c.city_id');
    final cityClause = cityFilter.sql;
    final employeeClause = query.employeeId == null ? '' : 'AND p.employee_id = ?';
    final rows = await _db.customSelect('''
      SELECT COALESCE(SUM(p.amount_cents), 0) AS collected_cents
      FROM sale_payments p
      JOIN sales s ON s.id = p.sale_id AND s.is_deleted = 0
      LEFT JOIN customers c ON c.id = s.customer_id
      WHERE p.payment_status = 'completed'
        AND p.paid_at >= ? AND p.paid_at < ?
        $cityClause
        $employeeClause
    ''', variables: [
      Variable<String>(start.toUtc().toIso8601String()),
      Variable<String>(endExclusive.toUtc().toIso8601String()),
      ...cityFilter.variables,
      if (query.employeeId != null) Variable<String>(query.employeeId!),
    ]).get();
    return rows.first.read<int>('collected_cents');
  }

  Future<List<FinancialCollection>> getCollections(FinancialQuery query) async {
    await _db.ensurePaymentTables();
    await _db.ensureEmployeesTable();
    final start = query.startDate.toLocal();
    final endExclusive = DateTime(
      query.endDate.year,
      query.endDate.month,
      query.endDate.day + 1,
    );
    final cityFilter = _cityFilter(query, 'c.city_id');
    final cityClause = cityFilter.sql;
    final employeeClause = query.employeeId == null ? '' : 'AND p.employee_id = ?';
    final rows = await _db.customSelect('''
      SELECT p.id AS payment_id, p.sale_id, p.amount_cents, p.paid_at,
             COALESCE(NULLIF(TRIM(c.name), ''), 'Cliente não informado') AS customer_name,
             COALESCE(NULLIF(TRIM(e.name), ''), 'Cobrador não informado') AS collector_name,
             pm.name AS payment_method,
             COALESCE((
               SELECT group_concat(items.product_name, ', ')
               FROM (
                 SELECT product_name FROM sale_items
                 WHERE sale_id = s.id ORDER BY line_number, id LIMIT 2
               ) AS items
             ), '') AS items_summary
      FROM sale_payments p
      JOIN sales s ON s.id = p.sale_id AND s.is_deleted = 0
      LEFT JOIN customers c ON c.id = s.customer_id
      LEFT JOIN employees e ON e.id = p.employee_id
      LEFT JOIN payment_methods pm ON pm.id = p.payment_method_id
      WHERE p.payment_status = 'completed'
        AND p.paid_at >= ? AND p.paid_at < ?
        $employeeClause
        $cityClause
      ORDER BY p.paid_at DESC, p.created_at DESC
    ''', variables: [
      Variable<String>(start.toUtc().toIso8601String()),
      Variable<String>(endExclusive.toUtc().toIso8601String()),
      if (query.employeeId != null) Variable<String>(query.employeeId!),
      ...cityFilter.variables,
    ]).get();

    return rows
        .map(
          (row) => FinancialCollection(
            paymentId: row.read<String>('payment_id'),
            saleId: row.read<String>('sale_id'),
            amountCents: row.read<int>('amount_cents'),
            paidAt: DateTime.parse(row.read<String>('paid_at')).toLocal(),
            customerName: row.read<String>('customer_name'),
            collectorName: row.read<String>('collector_name'),
            itemsSummary: row.read<String>('items_summary'),
            paymentMethod: row.readNullable<String>('payment_method'),
          ),
        )
        .toList(growable: false);
  }

  Future<List<FinancialEntryModel>> getSales(FinancialQuery query) async {
    await _db.ensureSalesTables();
    if (query.statuses.isEmpty) return const [];

    final start = query.startDate.toLocal();
    final endExclusive = DateTime(
      query.endDate.year,
      query.endDate.month,
      query.endDate.day + 1,
    );
    final statusPlaceholders = List.filled(query.statuses.length, '?').join(', ');
    final cityFilter = _cityFilter(query, 'c.city_id');
    final cityClause = cityFilter.sql;
    final employeeClause = query.employeeId == null ? '' : 'AND s.employee_id = ?';

    final variables = <Variable>[
      Variable<String>(start.toUtc().toIso8601String()),
      Variable<String>(endExclusive.toUtc().toIso8601String()),
      ...query.statuses.map(Variable<String>.new),
      ...cityFilter.variables,
      if (query.employeeId != null) Variable<String>(query.employeeId!),
    ];

    final rows = await _db.customSelect('''
      SELECT s.id, s.total_cents,
             COALESCE((
               SELECT SUM(p.amount_cents)
               FROM sale_payments p
               WHERE p.sale_id = s.id
                 AND p.payment_status = 'completed'
             ), 0) AS paid_cents,
             s.sold_at, s.status,
             s.payment_method, s.installments,
             COALESCE(NULLIF(TRIM(c.name), ''), 'Cliente Não informado') AS customer_name,
             COALESCE((
               SELECT group_concat(item.product_name, ', ')
               FROM (
                 SELECT product_name
                 FROM sale_items
                 WHERE sale_id = s.id
                 ORDER BY line_number, id
               LIMIT 2
             ) AS item
             ), '') AS items_summary,
             (SELECT COUNT(*) FROM sale_items WHERE sale_id = s.id) AS items_count,
             COALESCE(NULLIF(TRIM(ci.name), ''), 'Cidade não informada') AS city
      FROM sales s
      LEFT JOIN customers c ON c.id = s.customer_id
      LEFT JOIN cities ci ON ci.id = c.city_id AND ci.is_deleted = 0
      WHERE s.is_deleted = 0
        AND s.sold_at >= ?
        AND s.sold_at < ?
        AND s.status IN ($statusPlaceholders)
        $cityClause
        $employeeClause
      ORDER BY s.sold_at DESC, s.created_at DESC
    ''', variables: variables).get();

    final entries = rows
        .map((row) {
          final total = row.read<int>('total_cents');
          final paid = row.read<int>('paid_cents');
          return FinancialEntryModel(
              saleId: row.read<String>('id'),
              amountCents: total,
              paidCents: paid,
              pendingCents: (total - paid).clamp(0, total).toInt(),
              soldAt: DateTime.parse(row.read<String>('sold_at')).toLocal(),
              city: row.read<String>('city'),
              saleStatus: row.read<String>('status'),
              customerName: row.read<String>('customer_name'),
              paymentMethod: row.readNullable<String>('payment_method'),
              installments: row.read<int>('installments'),
              itemsSummary: row.read<String>('items_summary'),
              itemCount: row.read<int>('items_count'),
            );
        })
        .toList(growable: true);
    // No relatório geral, os vales pertencem ao período mesmo sem filtro por
    // funcionário; não dependa exclusivamente da lista de status da chamada.
    if (query.statuses.contains('voucher') || query.employeeId == null) {
      await _db.ensureEmployeeVouchersTable();
      final voucherRows = await _db.customSelect('''
        SELECT v.id, v.employee_id, v.voucher_date, v.amount_cents, v.observations
        FROM employee_vouchers v JOIN employees e ON e.id = v.employee_id
        WHERE v.voucher_date >= ? AND v.voucher_date < ? AND e.is_deleted = 0
          ${query.employeeId == null ? '' : 'AND v.employee_id = ?'}
        ORDER BY v.voucher_date DESC
      ''', variables: [
        Variable<String>(start.toLocal().toIso8601String()),
        Variable<String>(endExclusive.toLocal().toIso8601String()),
        if (query.employeeId != null) Variable<String>(query.employeeId!),
      ]).get();
      entries.addAll(voucherRows.map((row) => FinancialEntryModel(
        saleId: '', amountCents: -(row.read<int>('amount_cents')),
        employeeId: row.read<String>('employee_id'),
        soldAt: DateTime.parse(row.read<String>('voucher_date')).toLocal(),
        city: 'Vale', saleStatus: 'voucher',
        itemsSummary: row.readNullable<String>('observations') ?? '',
      )));
    }
    return entries;
  }

  ({String sql, List<Variable<String>> variables}) _cityFilter(
    FinancialQuery query,
    String column,
  ) {
    final clauses = <String>[];
    final variables = <Variable<String>>[];
    final allowed = query.allowedCityIds;
    if (allowed != null) {
      if (allowed.isEmpty) {
        clauses.add('AND 1 = 0');
      } else {
        final placeholders = List.filled(allowed.length, '?').join(', ');
        clauses.add('AND $column IN ($placeholders)');
        variables.addAll(allowed.map(Variable<String>.new));
      }
    }
    if (query.cityId != null) {
      clauses.add('AND $column = ?');
      variables.add(Variable<String>(query.cityId!));
    }
    return (sql: clauses.join(' '), variables: variables);
  }

}
