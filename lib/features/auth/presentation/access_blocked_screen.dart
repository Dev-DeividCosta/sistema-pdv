import 'package:flutter/material.dart';

/// Tela genérica para informar que o usuário não pode acessar um recurso.
class AccessBlockedScreen extends StatelessWidget {
  final String? title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AccessBlockedScreen({
    super.key,
    this.title,
    this.message,
    this.icon = Icons.block,
    this.actionLabel,
    this.onAction,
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
                  Icon(icon, size: 64, color: colorScheme.error),
                  const SizedBox(height: 20),
                  Text(
                    'Acesso não autorizado',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Você não tem autorização para acessar esta página.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: onAction ?? () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back),
                    label: Text(actionLabel ?? 'VOLTAR'),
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
