class ApiConfig {
  // ── Production (Railway) ──────────────────────────────────────────────────
  // Replace with the HTTPS URL from Railway dashboard after deploying
  // e.g. 'https://nemesis-api-production.up.railway.app'
  static const String _productionUrl = 'https://YOUR_RAILWAY_URL.up.railway.app';

  // ── Local dev on physical device (same WiFi as Mac) ───────────────────────
  static const String _localUrl = 'http://192.168.178.96:5172';

  // ── iOS Simulator ─────────────────────────────────────────────────────────
  // static const String _localUrl = 'http://localhost:5172';

  // Set to true when building for testers / App Store
  static const bool useProduction = bool.fromEnvironment('USE_PRODUCTION');

  static String get baseUrl => useProduction ? _productionUrl : _localUrl;
}
