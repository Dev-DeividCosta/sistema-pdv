import 'dart:async';

import 'package:flutter/material.dart';

import '../data/app_version_repository.dart';

/// Executa a checagem antes do fluxo de login e das telas do aplicativo.
/// Abre com a política local e revalida com o Supabase sem aguardar a rede.
class AppVersionGate extends StatefulWidget {
  final Widget child;

  const AppVersionGate({
    super.key,
    required this.child,
  });

  @override
  State<AppVersionGate> createState() => _AppVersionGateState();
}

class _AppVersionGateState extends State<AppVersionGate> {
  final AppVersionRepository _repository = AppVersionRepository();
  late Future<AppVersionCheck> _checkFuture;

  @override
  void initState() {
    super.initState();
    _checkFuture = _repository.loadLocalPolicy();
    unawaited(_refreshRemotePolicy());
  }

  Future<void> _refreshRemotePolicy() async {
    final remoteCheck = await _repository.refreshRemotePolicy();
    if (!mounted || remoteCheck == null) return;

    setState(() {
      _checkFuture = Future<AppVersionCheck>.value(remoteCheck);
    });
  }

  void _retry() {
    unawaited(_refreshRemotePolicy());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppVersionCheck>(
      future: _checkFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final check = snapshot.data;
        if (check == null) {
          return _VersionCheckErrorScreen(onRetry: _retry);
        }

        if (check.isOutdated) {
          return _AppUpdateRequiredScreen(
            installedBuild: check.installedBuild,
            minimumBuild: check.policy.minimumBuild,
            onRetry: _retry,
          );
        }

        return widget.child;
      },
    );
  }
}

class _AppUpdateRequiredScreen extends StatelessWidget {
  final int installedBuild;
  final int minimumBuild;
  final VoidCallback onRetry;

  const _AppUpdateRequiredScreen({
    required this.installedBuild,
    required this.minimumBuild,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.system_update_alt, size: 64, color: colorScheme.error),
                  const SizedBox(height: 20),
                  Text(
                    'Aplicativo desatualizado',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Esta versão precisa ser atualizada para continuar. '
                    'Instale a versão mais recente pela mesma fonte usada '
                    'para obter o aplicativo.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Build instalado: $installedBuild · Build mínimo: $minimumBuild',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('VERIFICAR NOVAMENTE'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VersionCheckErrorScreen extends StatelessWidget {
  final VoidCallback onRetry;

  const _VersionCheckErrorScreen({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 56),
              const SizedBox(height: 16),
              const Text(
                'Não foi possível verificar a versão do aplicativo.',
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
