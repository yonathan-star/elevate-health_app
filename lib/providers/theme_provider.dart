import 'package:flutter/material.dart';
import 'package:shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  static const String _isDarkKey = 'is_dark_theme';
  bool _isDark;

  ThemeProvider({bool initialIsDark = false}) : _isDark = initialIsDark {
    _loadThemePreference();
  }

  bool get isDark => _isDark;

  Future<void> _loadThemePreference() async {
    final prefs = await SharedPreferences.getInstance();
    _isDark = prefs.getBool(_isDarkKey) ?? false;
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _isDark = !_isDark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isDarkKey, _isDark);
    notifyListeners();
  }
}