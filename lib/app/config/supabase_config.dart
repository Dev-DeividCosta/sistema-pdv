class SupabaseConfig {
  const SupabaseConfig._();

  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://iiyzzrwgzsogzeknoqnl.supabase.co',
  );
  static const anonkey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_6iC3QKbFhdxVjLvIVRkaqg_Cwd67i_w',
  );
  static const powerSyncUrl = String.fromEnvironment(
    'POWERSYNC_URL',
    defaultValue: 'https://6b182949cccfdb19994e407d.powersync.journeyapps.com',
  );

  // Precisa corresponder ao scheme cadastrado no Android e ao redirect URL
  // permitido em Supabase > Authentication > URL Configuration.
  static const authRedirectUrl = 'io.supabase.flutter://login-callback/';
  static const authScheme = 'io.supabase.flutter';
}
