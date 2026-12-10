import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../data/datasources/itinerary_local_datasource.dart';
import '../../data/repositories/itinerary_repository_impl.dart';
import '../../domain/entities/itinerary_item.dart';
import '../../domain/repositories/itinerary_repository.dart';

final authenticatedUserIdProvider = StreamProvider.autoDispose<String?>((ref) async* {
  final auth = Supabase.instance.client.auth;
  yield auth.currentUser?.id;

  await for (final authState in auth.onAuthStateChange) {
    yield authState.session?.user.id;
  }
});

final itineraryLocalDataSourceProvider = Provider<ItineraryLocalDataSource>((ref) {
  return ItineraryLocalDataSource(
    ref.watch(appDatabaseProvider),
    ref.watch(powerSyncDatabaseProvider),
  );
});

final itineraryRepositoryProvider = Provider<ItineraryRepository>((ref) {
  return ItineraryRepositoryImpl(ref.watch(itineraryLocalDataSourceProvider));
});

final itineraryListProvider =
    StreamProvider.autoDispose.family<List<ItineraryItemEntity>, String>((ref, cityId) {
  final userId = ref.watch(authenticatedUserIdProvider).valueOrNull;
  if (userId == null) {
    return Stream.value(const <ItineraryItemEntity>[]);
  }

  return ref
      .watch(itineraryRepositoryProvider)
      .watchItineraryForCity(cityId, userId);
});

class ItineraryNotifier extends Notifier<AsyncValue<void>> {
  Future<void> _lastOperation = Future<void>.value();

  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _lastOperation.then((_) => operation());
    _lastOperation = next.catchError((_) {});
    return next;
  }

  Future<String> _requireAuthenticatedUserId() async {
    final userId = await ref.read(authenticatedUserIdProvider.future);
    if (userId == null || userId.isEmpty) {
      throw StateError('A signed-in user is required to update an itinerary.');
    }
    return userId;
  }

  Future<void> toggleVisited(ItineraryItemEntity item, String cityId) {
    return _enqueue(() async {
      state = const AsyncLoading();
      try {
        final userId = await _requireAuthenticatedUserId();
        await ref.read(itineraryRepositoryProvider).saveItineraryAction(
              userId: userId,
              customerId: item.customer.id,
              cityId: cityId,
              isVisited: !item.isVisited,
              visitOrder: item.isNew ? 999 : item.visitOrder,
            );
        state = const AsyncData(null);
      } catch (error, stackTrace) {
        debugPrint('Erro ao alternar visita: $error');
        state = AsyncError(error, stackTrace);
        rethrow;
      }
    });
  }

  Future<void> confirmNewCustomer(
    ItineraryItemEntity item,
    String cityId,
    int newOrder,
  ) {
    return _enqueue(() async {
      state = const AsyncLoading();
      try {
        final userId = await _requireAuthenticatedUserId();
        await ref.read(itineraryRepositoryProvider).saveItineraryAction(
              userId: userId,
              customerId: item.customer.id,
              cityId: cityId,
              visitOrder: newOrder,
              isVisited: false,
            );
        state = const AsyncData(null);
      } catch (error, stackTrace) {
        debugPrint('Erro ao confirmar novo cliente: $error');
        state = AsyncError(error, stackTrace);
        rethrow;
      }
    });
  }

  Future<void> updateFullListOrder(
    List<ItineraryItemEntity> items,
    String cityId,
  ) {
    return _enqueue(() async {
      state = const AsyncLoading();
      try {
        final userId = await _requireAuthenticatedUserId();
        await ref.read(itineraryRepositoryProvider).saveItineraryBatch(
              userId: userId,
              cityId: cityId,
              items: items,
            );
        state = const AsyncData(null);
      } catch (error, stackTrace) {
        debugPrint('Erro ao reordenar lista: $error');
        state = AsyncError(error, stackTrace);
        rethrow;
      }
    });
  }

  Future<void> resetAllVisits(String cityId) {
    return _enqueue(() async {
      state = const AsyncLoading();
      try {
        final userId = await _requireAuthenticatedUserId();
        await ref.read(itineraryRepositoryProvider).resetVisits(
              userId: userId,
              cityId: cityId,
            );
        state = const AsyncData(null);
      } catch (error, stackTrace) {
        debugPrint('Erro ao resetar visitas: $error');
        state = AsyncError(error, stackTrace);
        rethrow;
      }
    });
  }
}

final itineraryNotifierProvider =
    NotifierProvider<ItineraryNotifier, AsyncValue<void>>(ItineraryNotifier.new);
