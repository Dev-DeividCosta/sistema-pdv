import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/sync/supabase_connector.dart';
import '../../home/presentation/builders/dashboard_menu_builder.dart';
import '../../home/presentation/pages/dashboard_screen.dart';
import 'login_screen.dart';

class AuthGate extends StatefulWidget {
  final PowerSyncDatabase powerSyncDb;

  const AuthGate({
    super.key,
    required this.powerSyncDb,
  });

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final StreamSubscription<AuthState> _subscription;
  Session? _session;
  String? _syncUserId;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    _session = client.auth.currentSession;
    unawaited(_updatePowerSync(_session));
    _subscription = client.auth.onAuthStateChange.listen((data) {
      if (mounted) {
        setState(() => _session = data.session);
      }
      unawaited(_updatePowerSync(data.session));
    });
  }

  Future<void> _updatePowerSync(Session? session) async {
    if (session == null) {
      _syncUserId = null;
      await widget.powerSyncDb.disconnect();
      return;
    }

    if (_syncUserId == session.user.id) return;

    try {
      await widget.powerSyncDb.disconnect();
      await widget.powerSyncDb.connect(
        connector: SupabaseConnector(),
      );
      _syncUserId = session.user.id;
    } catch (error, stackTrace) {
      developer.log(
        'Não foi possível conectar o PowerSync.',
        name: 'auth_gate',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    unawaited(widget.powerSyncDb.disconnect());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_session == null) return const LoginScreen();
    return DashboardScreen(builder: DashboardBuilderImpl());
  }
}
