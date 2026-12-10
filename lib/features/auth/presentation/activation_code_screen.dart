import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/access_repository.dart';

class ActivationCodeScreen extends StatefulWidget {
  final String email;
  final Future<void> Function(AccessProfile profile) onActivated;
  final Future<void> Function() onSwitchAccount;

  const ActivationCodeScreen({
    super.key,
    required this.email,
    required this.onActivated,
    required this.onSwitchAccount,
  });

  @override
  State<ActivationCodeScreen> createState() => _ActivationCodeScreenState();
}

class _ActivationCodeScreenState extends State<ActivationCodeScreen> {
  final _controller = TextEditingController();
  final _repository = AccessRepository();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _activate() async {
    final code = _controller.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Informe os 6 dígitos do código.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final profile = await _repository.activateWithCode(code);
      await widget.onActivated(profile);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Código inválido, expirado ou não destinado a este email.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.lock_outline, size: 64, color: Colors.tealAccent),
                  const SizedBox(height: 20),
                  Text(
                    'Vincule seu acesso',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'O administrador deve abrir o seu perfil no sistema e informar o código de vínculo.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.email,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _controller,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    obscureText: false,
                    style: const TextStyle(fontSize: 28, letterSpacing: 8),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Código de 6 dígitos',
                      counterText: '',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _loading ? null : _activate,
                    child: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('VINCULAR ACESSO'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : widget.onSwitchAccount,
                    icon: const Icon(Icons.switch_account),
                    label: const Text('TROCAR DE CONTA'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(
                    'Se você não recebeu um código, solicite ao administrador o cadastro ou a reemissão do vínculo.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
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

class AccessPendingScreen extends StatelessWidget {
  final String? email;

  const AccessPendingScreen({super.key, this.email});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.pending_actions, size: 64, color: Colors.orangeAccent),
                  const SizedBox(height: 20),
                  Text(
                    'Acesso aguardando liberação',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    email == null
                        ? 'Solicite ao administrador o seu cadastro e o código de vínculo.'
                        : 'A conta $email ainda não possui um vínculo. Solicite o cadastro ao administrador.',
                    textAlign: TextAlign.center,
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

class InactiveAccessScreen extends StatelessWidget {
  final String email;
  final Future<void> Function() onSwitchAccount;

  const InactiveAccessScreen({
    super.key,
    required this.email,
    required this.onSwitchAccount,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.block, size: 64, color: Colors.redAccent),
                  const SizedBox(height: 20),
                  Text(
                    'Acesso inativado',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'O acesso da conta $email foi inativado por um administrador. '
                    'Procure o responsável pelo sistema para verificar a situação.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: onSwitchAccount,
                    icon: const Icon(Icons.switch_account),
                    label: const Text('TROCAR DE CONTA'),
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
