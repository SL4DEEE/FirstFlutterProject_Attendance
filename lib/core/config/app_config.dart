abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static bool get isConfigured {
    final uri = Uri.tryParse(supabaseUrl);
    final isSecure = uri?.scheme == 'https';
    final isLocalDevelopment = uri?.scheme == 'http' &&
        (uri?.host == 'localhost' || uri?.host == '127.0.0.1');
    return (isSecure || isLocalDevelopment) && supabasePublishableKey.isNotEmpty;
  }
}
