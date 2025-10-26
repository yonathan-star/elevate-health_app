import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  static const _prefsKey = 'is_dark_mode';
  bool _isDark = false;
  bool get isDark => _isDark;

  ThemeProvider({bool? initialIsDark}) {
    if (initialIsDark != null) {
      _isDark = initialIsDark;
      // no async load required
    } else {
      _loadFromPrefs();
    }
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isDark = prefs.getBool(_prefsKey) ?? false;
      notifyListeners();
    } catch (_) {
      // ignore prefs errors and keep default
    }
  }

  Future<void> toggleTheme() async {
    _isDark = !_isDark;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, _isDark);
    } catch (_) {
      // ignore prefs write failures
    }
  }
}

class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final color = Theme.of(context).colorScheme.onPrimary;
    return IconButton(
      icon: Icon(
        themeProvider.isDark ? Icons.dark_mode : Icons.light_mode,
        color: color,
      ),
      onPressed: () => themeProvider.toggleTheme(),
      tooltip: themeProvider.isDark
          ? 'Switch to Light Mode'
          : 'Switch to Dark Mode',
    );
  }
}
