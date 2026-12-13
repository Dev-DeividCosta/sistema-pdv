import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:powersync/powersync.dart' show PowerSyncDatabase;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/sync/supabase_connector.dart';
import '../../home/presentation/builders/dashboard_menu_builder.dart';
import '../../home/presentation/pages/dashboard_screen.dart';
import '../data/access_repository.dart';
import 'access_blocked_screen.dart';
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
  StreamSubscription<dynamic>? _employeeStatusSubscription;
  bool _employeeStatusLoaded = false;
  bool _employeeFound = false;
  bool _employeeInactive = false;
  bool _continueWithoutLinking = false;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    _session = client.auth.currentSession;
    _accessFuture = _session == null
        ? null
        : _accessRepository.ensureCurrentUserAccess();
    _watchEmployeeStatus(_session, notify: false);
    unawaited(_updatePowerSync(_session));
    _subscription = client.auth.onAuthStateChange.listen((data) {
      if (mounted) {
        setState(() {
          _session = data.session;
          _continueWithoutLinking = false;
          _accessFuture = data.session == null
              ? null
              : _accessRepository.ensureCurrentUserAccess();
        });
      }
      _watchEmployeeStatus(data.session);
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

  void _watchEmployeeStatus(Session? session, {bool notify = true}) {
    final oldSubscription = _employeeStatusSubscription;
    _employeeStatusSubscription = null;
    if (oldSubscription != null) unawaited(oldSubscription.cancel());

    final email = session?.user.email?.trim();
    if (email == null || email.isEmpty) {
      if (notify && mounted) {
        setState(() {
          _employeeStatusLoaded = true;
          _employeeFound = false;
          _employeeInactive = false;
        });
      } else {
        _employeeStatusLoaded = true;
        _employeeFound = false;
        _employeeInactive = false;
      }
      return;
    }

    if (notify && mounted) {
      setState(() {
        _employeeStatusLoaded = false;
        _employeeFound = false;
        _employeeInactive = false;
      });
    } else {
      _employeeStatusLoaded = false;
      _employeeFound = false;
      _employeeInactive = false;
    }

    _employeeStatusSubscription = widget.powerSyncDb
        .watch(
          '''
          SELECT is_active
          FROM employees
          WHERE lower(trim(email)) = lower(trim(?))
            AND COALESCE(is_deleted, 0) = 0
          LIMIT 1
          ''',
          parameters: [email],
          triggerOnTables: const ['employees'],
        )
        .listen(
      (dynamic rows) {
        final hasEmployee = rows is List && rows.isNotEmpty;
        final inactive = hasEmployee && !_isActive(rows.first['is_active']);
        if (!mounted) return;
        setState(() {
          _employeeStatusLoaded = true;
          _employeeFound = hasEmployee;
          _employeeInactive = inactive;
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        developer.log(
          'Não foi possível observar o status do funcionário sincronizado.',
          name: 'auth_gate',
          error: error,
          stackTrace: stackTrace,
        );
        if (mounted) {
          setState(() {
            _employeeStatusLoaded = true;
            _employeeFound = false;
            _employeeInactive = false;
          });
        }
      },
    );
  }

  bool _isActive(Object? value) {
    if (value == true) return true;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      return normalized == '1' || normalized == 'true' || normalized == 't';
    }
    return false;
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
    _employeeStatusSubscription?.cancel();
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

        if (_employeeInactive ||
            (snapshot.data != null && !snapshot.data!.isActive)) {
          return AccessBlockedScreen(
            title: 'Acesso inativado',
            message:
                'O acesso da conta ${session.user.email ?? 'atual'} foi inativado. '
                'Procure o administrador do sistema para verificar a situação.',
            icon: Icons.block,
            actionLabel: 'TROCAR DE CONTA',
            onAction: () => unawaited(_switchAccount()),
          );
        }

        if (snapshot.hasError) {
          if (_employeeStatusLoaded && _employeeFound && !_employeeInactive) {
            return DashboardScreen(
              builder: const DashboardBuilderImpl(isAdmin: false),
            );
          }
          return _AccessErrorScreen(onRetry: _retryAccessCheck);
        }

        if (!_employeeStatusLoaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final access = snapshot.data;
        if (access != null && access.isActive) {
          if (access.isAdmin && !_employeeFound && !_continueWithoutLinking) {
            return ActivationCodeScreen(
              email: session.user.email ?? 'Email não informado',
              onActivated: (_) async => _retryAccessCheck(),
              onSwitchAccount: _switchAccount,
              onContinueToDashboard: () async {
                if (!mounted) return;
                setState(() => _continueWithoutLinking = true);
              },
            );
          }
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
