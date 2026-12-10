import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../../../core/utils/uuid_generator.dart';
import '../../data/datasources/sale_local_datasource.dart';
import '../../data/repositories/sale_repository_impl.dart';
import '../../domain/entities/sale.dart';
import '../../domain/repositories/sale_repository.dart';
import '../../domain/usecases/complete_sale_usecase.dart';
import '../../domain/usecases/get_sale_history_usecase.dart';
import '../../domain/usecases/watch_products_usecase.dart';

final saleLocalDataSourceProvider = Provider<SaleLocalDataSource>(
  (ref) => SaleLocalDataSource(
    ref.watch(appDatabaseProvider),
    ref.watch(powerSyncDatabaseProvider),
  ),
);

final saleRepositoryProvider = Provider<SaleRepository>(
  (ref) => SaleRepositoryImpl(ref.watch(saleLocalDataSourceProvider)),
);

final saleProductsStreamProvider = StreamProvider.autoDispose<List<SaleProduct>>(
  (ref) => WatchProductsUseCase(ref.watch(saleRepositoryProvider))(),
);

final saleHistoryStreamProvider = StreamProvider.autoDispose<List<SaleEntity>>(
  (ref) => GetSaleHistoryUseCase(ref.watch(saleRepositoryProvider))(),
);

final saleByIdProvider = StreamProvider.autoDispose.family<SaleEntity, String>(
  (ref, id) => ref.watch(saleRepositoryProvider).watchSaleById(id),
);

final completeSaleUseCaseProvider = Provider<CompleteSaleUseCase>(
  (ref) => CompleteSaleUseCase(ref.watch(saleRepositoryProvider)),
);

class SaleCartState {
  final List<SaleItemDraft> items;
  final String? customerId;
  final String? employeeId;
  final int installments;
  /// Valor de desconto informado pelo usuário, preservado enquanto o carrinho muda.
  final int requestedDiscountCents;

  const SaleCartState({
    this.items = const [],
    this.customerId,
    this.employeeId,
    this.installments = 1,
    this.requestedDiscountCents = 0,
  });

  int get subtotalCents =>
      items.fold(0, (sum, item) => sum + item.totalCents);

  /// Valor efetivamente aplicado, limitado ao subtotal atual.
  int get discountCents =>
      requestedDiscountCents > subtotalCents
          ? subtotalCents
          : requestedDiscountCents;

  int get totalCents => subtotalCents - discountCents;

  SaleDraft toDraft() {
    return SaleDraft(
      customerId: customerId,
      employeeId: employeeId,
      installments: installments,
      discountCents: discountCents,
      soldAt: DateTime.now().toUtc(),
      items: List<SaleItemDraft>.unmodifiable(items),
    );
  }
}

class SaleCartNotifier extends AutoDisposeNotifier<SaleCartState> {
  @override
  SaleCartState build() => const SaleCartState();

  void addProduct(SaleProduct product) {
    if (product.stockQuantity <= 0) return;
    final index = state.items.indexWhere((item) => item.productId == product.id);
    if (index < 0) {
      state = SaleCartState(
        items: [
          ...state.items,
          SaleItemDraft(
            id: generateUuidV4(),
            productId: product.id,
            productName: product.name,
            quantity: 1,
            unitPriceCents: product.salePriceCents,
            stockAvailable: product.stockQuantity,
          ),
        ],
        customerId: state.customerId,
        employeeId: state.employeeId,
        installments: state.installments,
        requestedDiscountCents: state.requestedDiscountCents,
      );
      return;
    }

    final updatedItems = [...state.items];
    final item = updatedItems[index];
    if (item.quantity >= product.stockQuantity) return;
    updatedItems[index] = item.copyWith(
      quantity: item.quantity + 1,
      stockAvailable: product.stockQuantity,
    );
    _replaceItems(updatedItems);
  }

  void increment(String itemId) {
    final items = [...state.items];
    final index = items.indexWhere((item) => item.id == itemId);
    if (index < 0) return;
    if (items[index].quantity >= items[index].stockAvailable) return;
    items[index] = items[index].copyWith(quantity: items[index].quantity + 1);
    _replaceItems(items);
  }

  void decrement(String itemId) {
    final items = [...state.items];
    final index = items.indexWhere((item) => item.id == itemId);
    if (index < 0) return;
    final item = items[index];
    if (item.quantity <= 1) {
      items.removeAt(index);
    } else {
      items[index] = item.copyWith(quantity: item.quantity - 1);
    }
    _replaceItems(items);
  }

  void remove(String itemId) {
    _replaceItems(state.items.where((item) => item.id != itemId).toList());
  }

  void setInstallments(int installments) {
    state = SaleCartState(
      items: state.items,
      customerId: state.customerId,
      employeeId: state.employeeId,
      installments: installments,
      requestedDiscountCents: state.requestedDiscountCents,
    );
  }

  void setDiscountCents(int discountCents) {
    state = SaleCartState(
      items: state.items,
      customerId: state.customerId,
      employeeId: state.employeeId,
      installments: state.installments,
      requestedDiscountCents: discountCents < 0 ? 0 : discountCents,
    );
  }

  void setCustomerId(String? customerId) {
    state = SaleCartState(
      items: state.items,
      customerId: customerId,
      employeeId: state.employeeId,
      installments: state.installments,
      requestedDiscountCents: state.requestedDiscountCents,
    );
  }

  void setEmployeeId(String? employeeId) {
    state = SaleCartState(
      items: state.items,
      customerId: state.customerId,
      employeeId: employeeId,
      installments: state.installments,
      requestedDiscountCents: state.requestedDiscountCents,
    );
  }

  void clear() {
    state = const SaleCartState();
  }

  void _replaceItems(List<SaleItemDraft> items) {
    state = SaleCartState(
      items: List<SaleItemDraft>.unmodifiable(items),
      customerId: state.customerId,
      employeeId: state.employeeId,
      installments: state.installments,
      requestedDiscountCents: state.requestedDiscountCents,
    );
  }
}

final saleCartProvider =
    AutoDisposeNotifierProvider<SaleCartNotifier, SaleCartState>(
  SaleCartNotifier.new,
);

class CompleteSaleNotifier extends AutoDisposeAsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> complete(SaleDraft draft) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(completeSaleUseCaseProvider)(draft),
    );

    if (!state.hasError) {
      ref.read(saleCartProvider.notifier).clear();
      ref.invalidate(saleHistoryStreamProvider);
    }
  }
}


class UpdateSaleStatusNotifier extends AutoDisposeAsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> changeStatus(String saleId, String status) async {
    var disposed = false;
    ref.onDispose(() => disposed = true);
    state = const AsyncLoading();
    try {
      await ref.read(saleRepositoryProvider).updateStatus(saleId, status);
      if (disposed) return;
      state = const AsyncData<void>(null);
      ref.invalidate(saleByIdProvider(saleId));
      ref.invalidate(saleHistoryStreamProvider);
    } catch (error, stackTrace) {
      if (disposed) return;
      state = AsyncError<void>(error, stackTrace);
    }
  }
}

final updateSaleStatusProvider = AutoDisposeAsyncNotifierProvider<
    UpdateSaleStatusNotifier, void>(UpdateSaleStatusNotifier.new);

class DeleteSaleNotifier extends AutoDisposeAsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> deleteSale(String saleId) async {
    var disposed = false;
    ref.onDispose(() => disposed = true);
    state = const AsyncLoading();
    try {
      await ref.read(saleRepositoryProvider).deleteSale(saleId);
      if (disposed) return;
      state = const AsyncData<void>(null);
      ref.invalidate(saleByIdProvider(saleId));
      ref.invalidate(saleHistoryStreamProvider);
    } catch (error, stackTrace) {
      if (disposed) return;
      state = AsyncError<void>(error, stackTrace);
      rethrow;
    }
  }
}

final deleteSaleProvider =
    AutoDisposeAsyncNotifierProvider<DeleteSaleNotifier, void>(
  DeleteSaleNotifier.new,
);

final completeSaleProvider =
    AutoDisposeAsyncNotifierProvider<CompleteSaleNotifier, void>(
  CompleteSaleNotifier.new,
);
