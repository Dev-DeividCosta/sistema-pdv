import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:powersync/powersync.dart' show PowerSyncDatabase;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/sync/supabase_connector.dart';
import '../../home/presentation/builders/dashboard_menu_builder.dart';
import '../../home/presentation/pages/dashboard_screen.dart';
import '../data/access_repository.dart';
import 'activation_code_screen.dart';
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
  final _accessRepository = AccessRepository();
  Session? _session;
  String? _syncUserId;
  Future<AccessProfile?>? _accessFuture;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    _session = client.auth.currentSession;
    _accessFuture = _session == null
        ? null
        : _accessRepository.ensureCurrentUserAccess();
    unawaited(_updatePowerSync(_session));
    _subscription = client.auth.onAuthStateChange.listen((data) {
      if (mounted) {
        setState(() {
          _session = data.session;
          _accessFuture = data.session == null
              ? null
              : _accessRepository.ensureCurrentUserAccess();
        });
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
      await widget.powerSyncDb.connect(connector: SupabaseConnector());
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

  void _retryAccessCheck() {
    if (!mounted || _session == null) return;
    setState(() {
      _accessFuture = _accessRepository.ensureCurrentUserAccess();
    });
  }

  Future<void> _switchAccount() async {
    await Supabase.instance.client.auth.signOut();
  }

  @override
  void dispose() {
    _subscription.cancel();
    unawaited(widget.powerSyncDb.disconnect());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session == null) return const LoginScreen();

    final accessFuture = _accessFuture;
    if (accessFuture == null) return const LoginScreen();

    return FutureBuilder<AccessProfile?>(
      future: accessFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return _AccessErrorScreen(onRetry: _retryAccessCheck);
        }

        final access = snapshot.data;
        if (access != null && !access.isActive) {
          return InactiveAccessScreen(
            email: session.user.email ?? 'Email não informado',
            onSwitchAccount: _switchAccount,
          );
        }

        if (access != null && access.isActive) {
          return DashboardScreen(
            builder: DashboardBuilderImpl(isAdmin: access.isAdmin),
          );
        }

        return ActivationCodeScreen(
          email: session.user.email ?? 'Email não informado',
          onActivated: (_) async => _retryAccessCheck(),
          onSwitchAccount: _switchAccount,
        );
      },
    );
  }
}

class _AccessErrorScreen extends StatelessWidget {
  final VoidCallback onRetry;

  const _AccessErrorScreen({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 56),
              const SizedBox(height: 16),
              const Text(
                'Não foi possível verificar seu acesso agora.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onRetry,
                child: const Text('TENTAR NOVAMENTE'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
