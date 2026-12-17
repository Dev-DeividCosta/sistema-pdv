import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';
import '../../domain/entities/product.dart';
import '../../../auth/presentation/access_blocked_screen.dart';
import '../providers/product_form_provider.dart';
import 'product_list_page.dart';

class ProductStockPage extends ConsumerWidget {
  const ProductStockPage({super.key});

  String _number(int value) {
    final digits = value.abs().toString();
    final grouped = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) {
        grouped.write('.');
      }
      grouped.write(digits[index]);
    }
    return value < 0 ? '-$grouped' : grouped.toString();
  }

  String _money(double value) {
    final cents = (value * 100).round();
    final whole = cents.abs() ~/ 100;
    final decimal = (cents.abs() % 100).toString().padLeft(2, '0');
    final sign = cents < 0 ? '-' : '';
    return 'R\$ $sign${_number(whole)},$decimal';
  }

  List<_StockMetric> _metrics(List<ProductEntity> allProducts) {
    final products = allProducts.where((product) => product.isActive).toList();
    final lowStock = products
        .where((product) =>
            product.stockQuantity > 0 &&
            product.stockQuantity <= product.minimumStock)
        .length;
    final zeroStock = products
        .where((product) => product.stockQuantity == 0)
        .length;
    final negativeStock = products
        .where((product) => product.stockQuantity < 0)
        .length;
    final inventoryCost = products.fold<double>(
      0,
      (total, product) =>
          total + product.stockQuantity * product.costPrice,
    );
    final replenishmentCost = products.fold<double>(
      0,
      (total, product) =>
          total +
          (product.minimumStock - product.stockQuantity > 0
                  ? product.minimumStock - product.stockQuantity
                  : 0) *
              product.costPrice,
    );
    final totalStock = products.fold<int>(
      0,
      (total, product) => total + product.stockQuantity,
    );
    final inventorySalesValue = products.fold<double>(
      0,
      (total, product) =>
          total + product.stockQuantity * product.salePrice,
    );

    return [
      _StockMetric(
        'TOTAL DE PRODUTOS',
        _number(products.length),
        'produtos ativos',
        Icons.inventory_2_outlined,
        const Color(0xFF2980B9),
        ProductStockListFilter.all,
      ),
      _StockMetric(
        'ESTOQUE BAIXO',
        _number(lowStock),
        'no mínimo configurado',
        Icons.warning_amber_rounded,
        const Color(0xFFE67E22),
        ProductStockListFilter.low,
      ),
      _StockMetric(
        'ESTOQUE ZERADO',
        _number(zeroStock),
        'sem unidades disponíveis',
        Icons.remove_shopping_cart_outlined,
        const Color(0xFFE74C3C),
        ProductStockListFilter.zero,
      ),
      _StockMetric(
        'ESTOQUE NEGATIVO',
        _number(negativeStock),
        'quantidade abaixo de zero',
        Icons.trending_down_rounded,
        const Color(0xFFC0392B),
        ProductStockListFilter.negative,
      ),
      _StockMetric(
        'CUSTO DO ESTOQUE',
        _money(inventoryCost),
        'valor ao custo unitário',
        Icons.price_check_outlined,
        const Color(0xFF16845B),
        ProductStockListFilter.all,
      ),
      _StockMetric(
        'CUSTO DE REPOSIÇÃO',
        _money(replenishmentCost),
        'para atingir o estoque mínimo',
        Icons.shopping_cart_checkout_outlined,
        const Color(0xFF8E44AD),
        ProductStockListFilter.all,
      ),
      _StockMetric(
        'TOTAL DO ESTOQUE',
        _number(totalStock),
        'unidades em estoque',
        Icons.stacked_bar_chart_rounded,
        const Color(0xFF00ACC1),
        ProductStockListFilter.all,
      ),
      _StockMetric(
        'VALOR DE VENDA DO ESTOQUE',
        _money(inventorySalesValue),
        'valor pelo preço de venda',
        Icons.point_of_sale_outlined,
        const Color(0xFF16A085),
        ProductStockListFilter.all,
      ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!AccessControl.has(AppPermissions.manageProducts)) {
      return const AccessBlockedScreen();
    }
    final productsAsync = ref.watch(productsStreamProvider);

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFF2C2C2C),
      appBar: AppAppBar(
        title: 'Estoque',
        backgroundColor: AppMenuColors.products,
        showBackButton: true,
      ),
      bottomNavigationBar: const AppNavigationBar(),
      body: productsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppMenuColors.products),
        ),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Não foi possível carregar os dados do estoque.\n$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
        ),
        data: (products) {
          final metrics = _metrics(products);
          return LayoutBuilder(
            builder: (context, constraints) {
              final panelWidth = constraints.maxWidth > 732
                  ? 700.0
                  : constraints.maxWidth - 32;
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(0, 20, 0, 132),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 152)
                        .clamp(0.0, constraints.maxHeight)
                        .toDouble(),
                  ),
                  child: Center(
                    heightFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: panelWidth,
                        child: _StockDetailsPanel(metrics: metrics),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _StockDetailsPanel extends StatelessWidget {
  final List<_StockMetric> metrics;

  const _StockDetailsPanel({required this.metrics});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 19),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Divider(
                  color: theme.colorScheme.outlineVariant,
                  height: 1,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: Text(
                  'DETALHAMENTO',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Expanded(
                child: Divider(
                  color: theme.colorScheme.outlineVariant,
                  height: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 380 ? 1 : 2;
              const spacing = 8.0;
              final width =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: metrics
                    .map(
                      (metric) => SizedBox(
                        width: width,
                        child: _StockMetricCard(metric: metric),
                      ),
                    )
                    .toList(growable: false),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StockMetric {
  final String label;
  final String value;
  final String detail;
  final IconData icon;
  final Color color;
  final ProductStockListFilter filter;

  const _StockMetric(
    this.label,
    this.value,
    this.detail,
    this.icon,
    this.color,
    this.filter,
  );
}

class _StockMetricCard extends StatelessWidget {
  final _StockMetric metric;

  const _StockMetricCard({required this.metric});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: metric.color,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => ProductListPage(filter: metric.filter),
          ),
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 106),
          padding: const EdgeInsets.fromLTRB(11, 10, 11, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(metric.icon, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      metric.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.15,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  metric.value,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                metric.detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
