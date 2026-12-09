import 'package:flutter/material.dart';
import 'config/api_config.dart';
import 'features/releases/screens/release_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';

export 'theme/app_theme.dart' show AppColors, outlookBlue, themeNotifier;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([loadSavedTheme(), ApiConfig.loadSavedBaseUrl()]);
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  late final Future<bool> _isLoggedInFuture;

  @override
  void initState() {
    super.initState();
    _isLoggedInFuture = AuthService().isLoggedIn();
  }

  Widget _buildHome() {
    return FutureBuilder<bool>(
      future: _isLoggedInFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.data == true) {
          return const MainScreen();
        }
        return const LoginScreen();
      },
    );
  }

  bool _isReleasesRoute(String? routeName) {
    if (routeName == null) return false;
    final uri = Uri.tryParse(routeName);
    if (uri != null) {
      if (uri.path == '/releases' || uri.queryParameters['view'] == 'releases') {
        return true;
      }
    }
    return Uri.base.queryParameters['view'] == 'releases' ||
        Uri.base.fragment == '/releases';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, ThemeMode currentMode, _) {
        return MaterialApp(
          title: 'Aether Mail',
          debugShowCheckedModeBanner: false,
          themeMode: currentMode,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          onGenerateInitialRoutes: (initialRoute) {
            final homeRoute = MaterialPageRoute<void>(
              settings: const RouteSettings(name: '/'),
              builder: (_) => _buildHome(),
            );
            if (_isReleasesRoute(initialRoute)) {
              return [
                homeRoute,
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: '/releases'),
                  builder: (_) => const ReleaseScreen(),
                ),
              ];
            }
            return [homeRoute];
          },
          onGenerateRoute: (settings) {
            if (_isReleasesRoute(settings.name)) {
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => const ReleaseScreen(),
              );
            }
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => _buildHome(),
            );
          },
        );
      },
    );
  }
}
