import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:powersync/powersync.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

import 'package:sistema_pdv/app/config/supabase_config.dart';
import 'package:sistema_pdv/app/config/windows_oauth_protocol.dart';
import 'package:sistema_pdv/app/database/app_database.dart';
import 'package:sistema_pdv/app/database/powersync_schema.dart';
import 'package:sistema_pdv/app/providers/app_database_provider.dart';
import 'package:sistema_pdv/features/app_update/presentation/app_version_gate.dart';
import 'package:sistema_pdv/features/auth/presentation/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await registerWindowsOAuthProtocol(SupabaseConfig.authScheme);
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.anonkey,
  );

  final dir = await getApplicationSupportDirectory();
  final dbPath = join(dir.path, 'sistema_pdv_producao.sqlite');
  final voucherSchemaMarker = File('$dbPath.employee_vouchers_sync_v1');
  final employeeCitiesSchemaMarker = File('$dbPath.employee_cities_sync_v1');
  final hasMigratedVoucherSchema = await voucherSchemaMarker.exists();

  final powerSyncDb = PowerSyncDatabase(
    schema: hasMigratedVoucherSchema ? schema : schemaBeforeEmployeeVouchers,
    path: dbPath,
  );
  await powerSyncDb.initialize();

  if (!hasMigratedVoucherSchema) {
    final legacyTables = await powerSyncDb.getAll('''
      SELECT name
      FROM sqlite_master
      WHERE type = 'table' AND name = 'employee_vouchers'
    ''');
    if (legacyTables.isNotEmpty) {
      await powerSyncDb.execute('DROP TABLE IF EXISTS employee_vouchers');
    }
    await powerSyncDb.updateSchema(schema);
    await voucherSchemaMarker.writeAsString('1');
  }

  if (!await employeeCitiesSchemaMarker.exists()) {
    await powerSyncDb.updateSchema(schema);
    await employeeCitiesSchemaMarker.writeAsString('1');
  }

  final bancoDeDados = createDatabase(powerSyncDb);
  await bancoDeDados.ensureSalesTables();

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]).then((_) {
    runApp(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(bancoDeDados),
          powerSyncDatabaseProvider.overrideWithValue(powerSyncDb),
        ],
        child: MeuPDVApp(powerSyncDb: powerSyncDb),
      ),
    );
  });
}

class MeuPDVApp extends StatelessWidget {
  final PowerSyncDatabase powerSyncDb;

  const MeuPDVApp({
    super.key,
    required this.powerSyncDb,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = _buildAppTheme();
    return MaterialApp(
      title: 'Recanto dos Móveis',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      // A mesma identidade visual é usada nos dois modos para evitar que
      // cada tela tenha uma aparência diferente conforme o sistema.
      theme: appTheme,
      darkTheme: appTheme,
      home: AppVersionGate(
        child: AuthGate(powerSyncDb: powerSyncDb),
      ),
    );
  }

  ThemeData _buildAppTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: Colors.teal,
      brightness: Brightness.dark,
    );

    return ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFF131922),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF18202C),
          elevation: 2,
          centerTitle: true,
          foregroundColor: Colors.white,
        ),
        bottomAppBarTheme: const BottomAppBarThemeData(
          color: Color(0xFF18202C),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF008080),
          foregroundColor: Colors.white,
        ),
      );
  }
}
