import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../auth/presentation/access_blocked_screen.dart';
import '../../../../core/widgets/list/app_grouped_list_page.dart';
import '../../../../core/widgets/status_tag.dart';
import '../../domain/entities/product.dart';
import '../providers/product_form_provider.dart';
import 'product_form_page.dart';
import 'product_hub_page.dart';

enum ProductStockListFilter { all, low, zero, negative }

class ProductListPage extends ConsumerWidget {
  final ProductStockListFilter filter;

  const ProductListPage({
    super.key,
    this.filter = ProductStockListFilter.all,
  });

  String _money(double value) {
    return 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requiredPermission = filter == ProductStockListFilter.all
        ? AppPermissions.viewProducts
        : AppPermissions.manageProducts;
    if (!AccessControl.has(requiredPermission)) {
      return const AccessBlockedScreen();
    }
    final productsAsync = ref.watch(productsStreamProvider);
    final visibleProductsAsync = productsAsync.whenData((products) {
      if (filter == ProductStockListFilter.all) return products;
      return products.where((product) {
        if (!product.isActive) return false;
        switch (filter) {
          case ProductStockListFilter.all:
            return true;
          case ProductStockListFilter.low:
            return product.stockQuantity > 0 &&
                product.stockQuantity <= product.minimumStock;
          case ProductStockListFilter.zero:
            return product.stockQuantity == 0;
          case ProductStockListFilter.negative:
            return product.stockQuantity < 0;
        }
      }).toList(growable: false);
    });
    final title = switch (filter) {
      ProductStockListFilter.all => 'Lista de Produtos',
      ProductStockListFilter.low => 'Produtos com estoque baixo',
      ProductStockListFilter.zero => 'Produtos com estoque zerado',
      ProductStockListFilter.negative => 'Produtos com estoque negativo',
    };
    final emptyMessage = switch (filter) {
      ProductStockListFilter.all => 'Nenhum produto cadastrado.',
      ProductStockListFilter.low => 'Nenhum produto com estoque baixo.',
      ProductStockListFilter.zero => 'Nenhum produto com estoque zerado.',
      ProductStockListFilter.negative => 'Nenhum produto com estoque negativo.',
    };

    return AppGroupedListPage<ProductEntity>(
      title: title,
      appBarColor: AppMenuColors.products,
      searchHint: 'Buscar por nome ou código de barras...',
      emptyMessage: emptyMessage,
      noResultsMessage: 'Nenhum produto encontrado para',
      loadingErrorLabel: 'Erro ao carregar produtos',
      itemsAsync: visibleProductsAsync,
      actionLabel: 'Produto',
      actionBackgroundColor: AppMenuColors.products,

      searchFields: (product) => [
        product.name,
        product.barcode ?? '',
        product.description ?? '',
      ],

      groupKey: (product) => product.name,

      onAdd: () => AccessControl.pushIfAllowed(
        context,
        AppPermissions.manageProducts,
        (_) => const ProductFormPage(),
      ),

      itemBuilder: (context, product, index, total) {
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          leading: const CircleAvatar(
            backgroundColor: AppMenuColors.products,
            child: Icon(
              Icons.inventory_2,
              color: Colors.white,
            ),
          ),
          title: Text(
            product.name,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'Estoque: ${product.stockQuantity}  •  '
            'Venda: ${_money(product.salePrice)}',
            style: TextStyle(
              color: Colors.grey[400],
            ),
          ),
          trailing: StatusTag(
            text: product.isActive ? 'Ativo' : 'Inativo',
            color: product.isActive
                ? const Color(0xFF86C5A6)
                : Colors.redAccent,
          ),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductHubPage(
                  product: product,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
