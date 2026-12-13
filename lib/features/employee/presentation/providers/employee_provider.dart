import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../data/datasources/employee_local_datasource.dart';
import '../../data/repositories/employee_repository_impl.dart';
import '../../domain/entities/employee.dart';
import '../../domain/repositories/employee_repository.dart';
import '../../domain/usecases/save_employee_usecase.dart';

final employeeLocalDataSourceProvider = Provider<EmployeeLocalDataSource>(
  (ref) => EmployeeLocalDataSource(
    ref.watch(appDatabaseProvider),
    ref.watch(powerSyncDatabaseProvider),
  ),
);

final employeeRepositoryProvider = Provider<EmployeeRepository>(
  (ref) => EmployeeRepositoryImpl(
    ref.watch(employeeLocalDataSourceProvider),
  ),
);

final employeesStreamProvider = StreamProvider.autoDispose<List<EmployeeEntity>>(
  (ref) => ref.watch(employeeRepositoryProvider).watchEmployees(),
);

/// Resolves the authenticated account to the immutable employee record.
/// The email is used only to resolve the existing auth link; all subsequent
/// authorization and financial filters use EmployeeEntity.id.
final currentEmployeeProvider = FutureProvider.autoDispose<EmployeeEntity?>(
  (ref) async {
    final email = Supabase.instance.client.auth.currentUser?.email
        ?.trim()
        .toLowerCase();
    if (email == null || email.isEmpty) return null;

    final employees = await ref.watch(employeesStreamProvider.future);
    for (final employee in employees) {
      if (employee.email?.trim().toLowerCase() == email) return employee;
    }
    return null;
  },
);

final saveEmployeeUseCaseProvider = Provider<SaveEmployeeUseCase>(
  (ref) => SaveEmployeeUseCase(
    ref.watch(employeeRepositoryProvider),
  ),
);

class EmployeeFormNotifier extends AutoDisposeAsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> saveEmployee(EmployeeEntity employee) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(saveEmployeeUseCaseProvider)(employee),
    );
  }
}

final employeeFormProvider =
    AutoDisposeAsyncNotifierProvider<EmployeeFormNotifier, void>(
  EmployeeFormNotifier.new,
);
