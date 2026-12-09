import 'package:powersync/powersync.dart';

const schema = Schema([
  Table('customers', [
    Column.text('nome'),
    Column.text('apelido'),
    Column.text('cpf'),
    Column.text('rua'),
    Column.text('numero'),
    Column.text('complemento'),
    Column.text('bairro'),
    Column.text('city_id'),
    Column.text('uf'),
    Column.text('cep'),
    Column.text('telefone_fixo'),
    Column.text('celular'),
    Column.text('email'),
    Column.text('observacoes'),
    Column.integer('is_ativo'),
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
  Table('products', [
    Column.text('codigo_barras'),
    Column.text('nome_produto'),
    Column.real('preco_custo'),
    Column.real('preco_venda'),
    Column.integer('quantidade_estoque'),
    Column.integer('ativo'),
    Column.text('descricao'),
    Column.integer('estoque_minimo'),
    Column.text('created_at'),
    Column.text('updated_at'),
  ]),
  // Não há autenticação nem backend de sync neste estágio. O roteiro é local.
  // O nome interno separado permite adicionar a tabela sincronizada no futuro
  // sem colisão com esta fonte local.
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
    viewName: 'itinerary_items',
  ),
]);
