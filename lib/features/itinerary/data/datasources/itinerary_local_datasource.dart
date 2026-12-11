import 'package:drift/drift.dart';
import 'package:powersync/powersync.dart';

import '../../../../app/database/app_database.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../../customer/data/models/customer_model.dart';
import '../../domain/entities/itinerary_item.dart';

class ItineraryLocalDataSource {
  final AppDatabase _db;
  final PowerSyncDatabase _powerSyncDb;

  bool _legacyRowsMigrated = false;
  Future<void>? _legacyMigration;

  ItineraryLocalDataSource(this._db, this._powerSyncDb);

  static const String _itineraryQuery = '''
    WITH payment_summary AS (
      SELECT sale_id,
             SUM(amount_cents) AS paid_cents,
             MAX(paid_at) AS last_payment_at
      FROM sale_payments
      WHERE payment_status = 'completed'
      GROUP BY sale_id
    ), customer_sales AS (
      SELECT s.customer_id,
             COUNT(*) AS purchase_count,
             SUM(CASE
               WHEN s.status NOT IN ('returned')
                    AND s.total_cents > COALESCE(p.paid_cents, 0)
                 THEN s.total_cents - COALESCE(p.paid_cents, 0)
               ELSE 0
             END) AS pending_amount_cents,
             MIN(CASE
               WHEN s.status NOT IN ('returned')
                    AND s.total_cents > COALESCE(p.paid_cents, 0)
                 THEN COALESCE(p.last_payment_at, s.sold_at)
               ELSE NULL
             END) AS pending_reference_at
      FROM sales AS s
      LEFT JOIN payment_summary AS p ON p.sale_id = s.id
      WHERE s.is_deleted = 0
      GROUP BY s.customer_id
    )
    SELECT
      c.id AS id,
      c.name AS name,
      c.nickname AS nickname,
      c.tax_id AS tax_id,
      c.address AS address,
      c.address_number AS address_number,
      c.address_complement AS address_complement,
      c.neighborhood AS neighborhood,
      c.city_id AS city_id,
      c.state_code AS state_code,
      c.postal_code AS postal_code,
      c.landline_phone AS landline_phone,
      c.mobile_phone AS mobile_phone,
      c.email AS email,
      c.notes AS notes,
      c.is_active AS is_active,
      c.created_at AS created_at,
      i.id AS itinerary_item_id,
      i.is_visited AS itinerary_is_visited,
      i.visit_order AS itinerary_visit_order,
      COALESCE(cs.purchase_count, 0) AS purchase_count,
      COALESCE(cs.pending_amount_cents, 0) AS pending_amount_cents,
      cs.pending_reference_at
    FROM customers AS c
    LEFT JOIN itinerary_items AS i
      ON i.customer_id = c.id
      AND i.user_id = ?
      AND i.city_id = ?
    LEFT JOIN customer_sales AS cs ON cs.customer_id = c.id
    WHERE c.city_id = ?
      AND COALESCE(c.is_deleted, 0) = 0
    ORDER BY lower(c.name)
  ''';

  /// Observa clientes e itens do roteiro pelo watcher do PowerSync.
  /// Mudanças locais ou baixadas do servidor atualizam o stream automaticamente.
  Stream<List<ItineraryItemEntity>> watchItineraryForCity(
    String cityId,
    String userId,
  ) async* {
    await _migrateLegacyItems(userId);

    yield* _powerSyncDb
        .watch(
          _itineraryQuery,
          parameters: [userId, cityId, cityId],
        )
        .map((rows) {
          final items = rows.map((row) {
            final customer = CustomerModel.fromRow(row);
            final itineraryItemId = row['itinerary_item_id'] as String?;
            return ItineraryItemEntity(
              customer: customer,
              itineraryItemId: itineraryItemId,
              isVisited: _asBool(row['itinerary_is_visited']),
              visitOrder: _asInt(row['itinerary_visit_order']),
              isNew: itineraryItemId == null,
              purchaseCount: _asInt(row['purchase_count']),
              pendingAmountCents: _asInt(row['pending_amount_cents']),
              pendingReferenceAt: _asDateTime(row['pending_reference_at']),
            );
          }).toList();

          items.sort((first, second) {
            if (first.isNew && !second.isNew) return 1;
            if (!first.isNew && second.isNew) return -1;
            final orderComparison = first.visitOrder.compareTo(second.visitOrder);
            if (orderComparison != 0) return orderComparison;
            final nameComparison = first.customer.name
                .toLowerCase()
                .compareTo(second.customer.name.toLowerCase());
            return nameComparison != 0
                ? nameComparison
                : first.customer.id.compareTo(second.customer.id);
          });

          return items;
        });
  }

  Future<void> saveItineraryItem({
    required String userId,
    required String customerId,
    required String cityId,
    bool? isVisited,
    int? visitOrder,
  }) async {
    await _migrateLegacyItems(userId);
    await _writeItineraryItem(
      userId: userId,
      customerId: customerId,
      cityId: cityId,
      isVisited: isVisited,
      visitOrder: visitOrder,
    );
  }

  Future<void> _writeItineraryItem({
    required String userId,
    required String customerId,
    required String cityId,
    bool? isVisited,
    int? visitOrder,
  }) async {
    _validateIdentifiers(userId, customerId, cityId);
    if (visitOrder != null && visitOrder < 0) {
      throw ArgumentError.value(visitOrder, 'visitOrder', 'Must be non-negative.');
    }

    final existing = await (_db.select(_db.itineraryItems)
          ..where(
            (row) =>
                row.userId.equals(userId) &
                row.customerId.equals(customerId) &
                row.cityId.equals(cityId),
          ))
        .getSingleOrNull();

    if (existing != null) {
      await (_db.update(_db.itineraryItems)
            ..where((row) => row.id.equals(existing.id)))
          .write(
        ItineraryItemsCompanion(
          isVisited: isVisited == null ? const Value.absent() : Value(isVisited),
          visitOrder: visitOrder == null ? const Value.absent() : Value(visitOrder),
        ),
      );
      return;
    }

    final id = generateUuidV5('itinerary_items:$userId:$cityId:$customerId');
    await _db.into(_db.itineraryItems).insert(
          ItineraryItemsCompanion.insert(
            id: id,
            userId: userId,
            customerId: customerId,
            cityId: cityId,
            isVisited: Value(isVisited ?? false),
            visitOrder: Value(visitOrder ?? 0),
            createdAt: Value(DateTime.now().toUtc()),
          ),
        );
  }

  Future<void> updateListOrderBatch({
    required String userId,
    required String cityId,
    required List<ItineraryItemEntity> items,
  }) async {
    await _migrateLegacyItems(userId);
    await _db.transaction(() async {
      for (var index = 0; index < items.length; index++) {
        await _writeItineraryItem(
          userId: userId,
          customerId: items[index].customer.id,
          cityId: cityId,
          visitOrder: index,
          isVisited: items[index].isVisited,
        );
      }
    });
  }

  Future<void> resetVisits({
    required String userId,
    required String cityId,
  }) async {
    await _migrateLegacyItems(userId);
    if (userId.isEmpty || cityId.isEmpty) {
      throw ArgumentError('User and city identifiers must not be empty.');
    }
    await (_db.update(_db.itineraryItems)
          ..where((row) => row.userId.equals(userId) & row.cityId.equals(cityId)))
        .write(const ItineraryItemsCompanion(isVisited: Value(false)));
  }

  Future<void> _migrateLegacyItems(String userId) async {
    if (_legacyRowsMigrated) return;
    final runningMigration = _legacyMigration;
    if (runningMigration != null) {
      await runningMigration;
      return;
    }

    final migration = _copyLegacyItems(userId);
    _legacyMigration = migration;
    try {
      await migration;
      _legacyRowsMigrated = true;
    } finally {
      _legacyMigration = null;
    }
  }

  Future<void> _copyLegacyItems(String userId) async {
    final legacySources = await _db.customSelect('''
      SELECT name
      FROM sqlite_master
      WHERE name IN ('legacy_itinerary_items', 'local_itinerary_items')
    ''').get();
    final sourceNames = legacySources.map((row) => row.read<String>('name')).toSet();
    final sourceTable = sourceNames.contains('legacy_itinerary_items')
        ? 'legacy_itinerary_items'
        : sourceNames.contains('local_itinerary_items')
            ? 'local_itinerary_items'
            : null;

    // A tabela local da versão anterior pode já ter sido removida pelo upgrade.
    if (sourceTable == null) return;

    final legacyRows = await _db.customSelect('''
      SELECT customer_id, city_id, visit_order, is_visited
      FROM $sourceTable
    ''').get();

    await _db.transaction(() async {
      for (final row in legacyRows) {
        final customerId = row.read<String>('customer_id');
        final cityId = row.read<String>('city_id');
        if (customerId.isEmpty || cityId.isEmpty) continue;

        await _writeItineraryItem(
          userId: userId,
          customerId: customerId,
          cityId: cityId,
          visitOrder: row.read<int>('visit_order') < 0
              ? 0
              : row.read<int>('visit_order'),
          isVisited: _asBool(row.read<int>('is_visited')),
        );
      }
      await _db.customStatement('DELETE FROM $sourceTable');
    });
  }

  static void _validateIdentifiers(
    String userId,
    String customerId,
    String cityId,
  ) {
    if (userId.isEmpty || customerId.isEmpty || cityId.isEmpty) {
      throw ArgumentError('User, customer and city identifiers must not be empty.');
    }
  }

  static bool _asBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      return value.trim().toLowerCase() == 'true' || value.trim() == '1';
    }
    return false;
  }

  static int _asInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static DateTime? _asDateTime(Object? value) {
    final text = value?.toString();
    if (text == null || text.isEmpty) return null;
    return DateTime.tryParse(text)?.toLocal();
  }
}
