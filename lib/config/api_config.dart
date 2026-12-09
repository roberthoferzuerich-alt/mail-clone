import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://rhz.internet-box.ch:8444/api',
  );

  static const String localLaragonUrl = 'http://mail-clone-backend.test/api';
  static const String localArtisanUrl = 'http://127.0.0.1:8000/api';
  static const String _prefKey = 'custom_api_base_url';

  static String _baseUrl = defaultBaseUrl;
  static String get baseUrl => _baseUrl;

  static const Duration defaultTimeout = Duration(seconds: 15);

  static Future<void> loadSavedBaseUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey)?.trim();
      if (saved != null && saved.isNotEmpty) {
        _baseUrl = _normalize(saved);
      }
    } catch (_) {
      // Fallback to default URL.
    }
  }

  static Future<void> setBaseUrl(String url) async {
    final normalized = _normalize(url);
    _baseUrl = normalized.isEmpty ? defaultBaseUrl : normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, _baseUrl);
    } catch (_) {
      // Ignore storage errors.
    }
  }

  static String _normalize(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
