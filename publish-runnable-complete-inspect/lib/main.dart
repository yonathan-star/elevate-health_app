import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'providers/sugar_provider.dart';
import 'services/notification_service.dart';
import 'widgets/theme_toggle.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  // Read persisted theme preference early so ThemeProvider can be constructed
  // with the correct initial value to avoid a theme flicker on startup.
  final prefs = await SharedPreferences.getInstance();
  final initialIsDark = prefs.getBool('is_dark_mode') ?? false;
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );
  try {
    await NotificationService.init(); // notifications ready early
  } catch (e, st) {
    // Don't crash the app if notification init fails on a device; log and continue.
    // This can happen when platform integration is missing or permissions API
    // surfaces an unexpected error on some devices.
    debugPrint('NotificationService.init() failed: $e');
    debugPrint('$st');
  }
  runApp(MyApp(initialIsDark: initialIsDark));
}

class MyApp extends StatefulWidget {
  final bool initialIsDark;
  const MyApp({super.key, required this.initialIsDark});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _onboardingComplete = false;
  bool _loading = true;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  // Keep provider instances on the State so they are not recreated on every
  // build. Recreating providers during a theme change was causing listeners
  // and mounted contexts to be torn down which produced many "unmounted"
  // exceptions and navigation resets.
  late final SugarProvider _sugarProvider;
  late final ThemeProvider _themeProvider;
  late final Widget _authStream;

  @override
  void initState() {
    super.initState();
    _checkOnboarding();
    // initialize providers once
    _sugarProvider = SugarProvider();
    _themeProvider = ThemeProvider(initialIsDark: widget.initialIsDark);
    // Developer helper: optionally force the streak length at startup by
    // passing --dart-define=FORCE_STREAK_DAYS=<n> to `flutter run`.
    const envVal = String.fromEnvironment('FORCE_STREAK_DAYS', defaultValue: '');
    if (envVal.isNotEmpty) {
      try {
        final n = int.parse(envVal);
        // Fire-and-forget; the provider will persist when signed in.
        Future.microtask(() async {
          await _sugarProvider.forceSetStreak(n);
          debugPrint('Forced streak to $n days via FORCE_STREAK_DAYS');
        });
      } catch (e) {
        debugPrint('Invalid FORCE_STREAK_DAYS value: $envVal');
      }
    }
    // Create a single StreamBuilder instance for auth state and reuse it
    // across rebuilds. Recreating the StreamBuilder (and therefore the
    // HomeScreen) on theme changes caused the app to jump back to the
    // initial Home tab. Keeping the StreamBuilder instance avoids that.
    _authStream = StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user != null) {
          if (user.emailVerified) {
            return const HomeScreenWithExtras();
          }
        }
        return const LoginScreen();
      },
    );
  }

  @override
  void dispose() {
    // dispose providers we created
    try {
      _sugarProvider.dispose();
    } catch (_) {}
    try {
      _themeProvider.dispose();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _checkOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _onboardingComplete = prefs.getBool('onboarding_complete') ?? false;
      _loading = false;
    });
  }

  void _finishOnboarding() {
    setState(() {
      _onboardingComplete = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Use the .value constructor to hand pre-created instances that live
        // on this State object. This avoids recreating them during builds.
        ChangeNotifierProvider.value(value: _sugarProvider),
        ChangeNotifierProvider.value(value: _themeProvider),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            title: 'Elevate Health',
            theme: () {
              const primaryGreen = Color(0xFF2F8A4A); // aesthetic green
              final scheme =
                  ColorScheme.fromSeed(
                    seedColor: primaryGreen,
                    brightness: Brightness.light,
                  ).copyWith(
                    surface: Colors.white,
                    primary: primaryGreen,
                    onPrimary: Colors.white,
                  );
              return ThemeData(
                colorScheme: scheme,
                scaffoldBackgroundColor: const Color(0xFFF6FBF6),
                primaryColor: scheme.primary,
                fontFamily: 'Poppins',
                appBarTheme: AppBarTheme(
                  backgroundColor: scheme.primary,
                  // Use onBackground so transparent AppBars show readable icons/text
                  foregroundColor: scheme.onBackground,
                  elevation: 0,
                ),
                floatingActionButtonTheme: FloatingActionButtonThemeData(
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                ),
                bottomNavigationBarTheme: BottomNavigationBarThemeData(
                  selectedItemColor: scheme.primary,
                  unselectedItemColor: scheme.onSurface.withAlpha(
                    (0.6 * 255).toInt(),
                  ),
                  backgroundColor: scheme.surface,
                ),
              );
            }(),
            darkTheme: () {
              const primaryGreen = Color(0xFF2F8A4A);
              final scheme =
                  ColorScheme.fromSeed(
                    seedColor: primaryGreen,
                    brightness: Brightness.dark,
                  ).copyWith(
                    surface: const Color(0xFF0B1F12),
                    primary: primaryGreen,
                    onPrimary: Colors.white,
                  );
              return ThemeData.dark().copyWith(
                colorScheme: scheme,
                primaryColor: scheme.primary,
                appBarTheme: AppBarTheme(
                  backgroundColor: scheme.surface,
                  foregroundColor: scheme.onSurface,
                  elevation: 0,
                ),
                floatingActionButtonTheme: FloatingActionButtonThemeData(
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                ),
                bottomNavigationBarTheme: BottomNavigationBarThemeData(
                  selectedItemColor: scheme.primary,
                  unselectedItemColor: scheme.onSurface.withAlpha(
                    (0.6 * 255).toInt(),
                  ),
                  backgroundColor: scheme.surface,
                ),
              );
            }(),
            themeMode: themeProvider.isDark ? ThemeMode.dark : ThemeMode.light,
            navigatorKey: _navigatorKey,
            home: _loading
                ? const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  )
                : !_onboardingComplete
                    ? OnboardingScreen(onFinish: _finishOnboarding)
                    : _authStream,
          );
        },
      ),
    );
  }
}

class HomeScreenWithExtras extends StatelessWidget {
  const HomeScreenWithExtras({super.key});

  @override
  Widget build(BuildContext context) {
    return const HomeScreen();
  }
}
