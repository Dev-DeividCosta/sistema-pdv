/// Versionamento usado pelo bloqueio de builds antigos.
///
/// Mantenha APP_BUILD_NUMBER igual ao build do pubspec.yaml em todos os
/// targets. Exemplo: version: 1.0.0+2 e --dart-define=APP_BUILD_NUMBER=2.
class AppVersionConfig {
  AppVersionConfig._();

  static const int installedBuild = int.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: 1,
  );

  /// Fallback para a primeira execução sem internet e sem política em cache.
  /// Atualize esse valor junto com o app se o mínimo local precisar mudar.
  static const int fallbackMinimumBuild = 1;

  static const String controlTable = 'app_release_control';
}
