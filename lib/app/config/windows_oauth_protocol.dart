import 'dart:io';

import 'package:win32_registry/win32_registry.dart';

/// Registra o deep link OAuth para o usuário atual do Windows, sem exigir admin.
Future<void> registerWindowsOAuthProtocol(String scheme) async {
  if (!Platform.isWindows) return;

  final root = Registry.currentUser;
  try {
    final protocolKey = root.createKey('Software\\Classes\\$scheme');
    try {
      protocolKey.createValue(
        const StringValue('', 'URL:OAuth callback'),
      );
      protocolKey.createValue(
        const StringValue('URL Protocol', ''),
      );
    } finally {
      protocolKey.close();
    }

    final commandKey = root.createKey(
      'Software\\Classes\\$scheme\\shell\\open\\command',
    );
    try {
      commandKey.createValue(
        StringValue(
          '',
          '"${Platform.resolvedExecutable}" "%1"',
        ),
      );
    } finally {
      commandKey.close();
    }
  } finally {
    root.close();
  }
}
