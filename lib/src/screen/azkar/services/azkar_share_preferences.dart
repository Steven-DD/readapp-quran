import 'package:shared_preferences/shared_preferences.dart';
import 'package:al_furkan/src/screen/azkar/models/azkar_share_settings.dart';

/// Persists and loads [AzkarShareSettings] via SharedPreferences.
class AzkarSharePreferences {
  static const _keySettings = 'azkar_share_settings_v2';
  static const _keyFavoriteTheme = 'azkar_favorite_theme';
  static const _keyFavoriteTemplate = 'azkar_favorite_template';

  static Future<bool> saveSettings(AzkarShareSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySettings, settings.toJsonString());
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<AzkarShareSettings?> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString(_keySettings);
      if (json == null) return null;
      return AzkarShareSettings.fromJsonString(json);
    } catch (e) {
      return null;
    }
  }

  static Future<bool> saveFavoriteTheme(String themeId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyFavoriteTheme, themeId);
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<String?> loadFavoriteTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyFavoriteTheme);
    } catch (e) {
      return null;
    }
  }

  static Future<bool> saveFavoriteTemplate(String templateType) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyFavoriteTemplate, templateType);
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<String?> loadFavoriteTemplate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyFavoriteTemplate);
    } catch (e) {
      return null;
    }
  }

  static Future<bool> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keySettings);
      await prefs.remove(_keyFavoriteTheme);
      await prefs.remove(_keyFavoriteTemplate);
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> hasSavedSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.containsKey(_keySettings);
    } catch (e) {
      return false;
    }
  }
}
