import 'package:powersync/powersync.dart';

const _baseTables = <Table>[
  Table('customers', [
    Column.text('name'),
    Column.text('nickname'),
    Column.text('tax_id'),
    Column.text('address'),
    Column.text('address_number'),
    Column.text('address_complement'),
    Column.text('neighborhood'),
    Column.text('city_id'),
    Column.text('state_code'),
    Column.text('postal_code'),
    Column.text('landline_phone'),
    Column.text('mobile_phone'),
    Column.text('email'),
    Column.text('notes'),
    Column.integer('is_active'),
    Column.integer('is_deleted'),
    Column.text('created_at'),
  ]),
  Table('cities', [
    Column.text('name'),
    Column.text('state'),
    Column.integer('is_active'),
    Column.integer('is_deleted'),
    Column.text('created_at'),
  ]),
  Table('payment_methods', [
    Column.text('name'),
    Column.integer('is_active'),
    Column.integer('is_deleted'),
    Column.text('created_at'),
  ]),
  Table('companies', [
    Column.text('legal_name'),
    Column.text('trade_name'),
    Column.text('tax_id'),
    Column.text('phone'),
    Column.text('email'),
    Column.text('address'),
    Column.text('address_number'),
    Column.text('address_complement'),
    Column.text('district'),
    Column.text('city'),
    Column.text('state'),
    Column.text('postal_code'),
    Column.integer('is_active'),
    Column.integer('is_deleted'),
    Column.text('created_at'),
  ]),
  Table('employees', [
    Column.text('name'),
    Column.text('email'),
    Column.text('nickname'),
    Column.text('tax_id'),
    Column.integer('is_active'),
    Column.integer('is_deleted'),
    Column.text('created_at'),
    Column.real('commission_percent'),
    Column.real('collection_commission_percent'),
    Column.text('role'),
  ]),
  Table('employee_cities', [
    Column.text('employee_id'),
    Column.text('city_id'),
    Column.text('created_at'),
  ]),
  Table('products', [
    Column.text('barcode'),
    Column.text('name'),
    Column.real('cost_price'),
    Column.real('sale_price'),
    Column.integer('stock_quantity'),
    Column.integer('is_active'),
    Column.text('description'),
    Column.integer('minimum_stock'),
    Column.integer('is_deleted'),
    Column.text('created_at'),
    Column.text('updated_at'),
  ]),
  Table('itinerary_items', [
    Column.text('user_id'),
    Column.text('customer_id'),
    Column.text('city_id'),
    Column.integer('visit_order'),
    Column.integer('is_visited'),
    Column.text('created_at'),
  ]),
  Table.localOnly(
    'local_itinerary_items',
    [
      Column.text('user_id'),
      Column.text('customer_id'),
      Column.text('city_id'),
      Column.integer('visit_order'),
      Column.integer('is_visited'),
      Column.text('created_at'),
    ],
    viewName: 'legacy_itinerary_items',
  ),
];

/// Schema anterior à sincronização de vendas. Usado uma única vez para abrir
/// bancos que ainda contêm as tabelas locais antigas com esses nomes.
const legacyCompatibleSchema = Schema(_baseTables);

const _salesTables = <Table>[
  ..._baseTables,
  Table('sales', [
    Column.text('customer_id'),
    Column.text('employee_id'),
    Column.text('status'),
    Column.text('payment_method'),
    Column.integer('installments'),
    Column.integer('subtotal_cents'),
    Column.integer('discount_cents'),
    Column.integer('total_cents'),
    Column.text('sold_at'),
    Column.text('created_at'),
    Column.integer('is_deleted'),
  ]),
  Table('sale_items', [
    Column.text('sale_id'),
    Column.text('product_id'),
    Column.text('product_name'),
    Column.integer('quantity'),
    Column.integer('line_number'),
    Column.integer('unit_price_cents'),
    Column.integer('total_cents'),
  ]),
  Table('sale_payments', [
    Column.text('sale_id'),
    Column.text('employee_id'),
    Column.text('payment_method_id'),
    Column.integer('amount_cents'),
    Column.text('payment_status'),
    Column.text('payment_type'),
    Column.text('paid_at'),
    Column.text('created_at'),
  ]),
];

/// Schema de transição usado uma vez para remover a antiga tabela local antes
/// de substituir o schema por uma view sincronizada com o mesmo nome.
const schemaBeforeEmployeeVouchers = Schema(_salesTables);

const schema = Schema([
  ..._salesTables,
  Table('employee_vouchers', [
    Column.text('employee_id'),
    Column.text('voucher_date'),
    Column.integer('amount_cents'),
    Column.text('observations'),
    Column.text('created_at'),
  ]),
]);
