import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/navigation/app_routes.dart';
import 'core/network/api_client.dart';
import 'core/storage/local_storage.dart';
import 'core/storage/storage_keys.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/loading_view.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/data/session_store.dart';
import 'features/auth/presentation/login_page.dart';
import 'features/auth/presentation/register_page.dart';
import 'features/auth/state/auth_provider.dart';
import 'features/home/data/stats_repository.dart';
import 'features/inspections/data/inspections_repository.dart';
import 'features/shell/presentation/app_shell.dart';

class SigseApp extends StatefulWidget {
  const SigseApp({super.key, required this.storage, required this.apiClient});

  final LocalStorage storage;
  final ApiClient apiClient;

  @override
  State<SigseApp> createState() => _SigseAppState();
}

class _SigseAppState extends State<SigseApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final AuthProvider _auth;
  late ThemeMode _themeMode;
  bool? _wasAuthenticated;

  @override
  void initState() {
    super.initState();
    _themeMode = switch (widget.storage.readString(StorageKeys.themeMode)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _auth = AuthProvider(
      repository: AuthRepository(widget.apiClient),
      sessionStore: SessionStore(widget.storage),
      apiClient: widget.apiClient,
    )..addListener(_onAuthChanged);
    _auth.restoreSession();
  }

  Future<bool> _changeTheme(ThemeMode mode) async {
    final saved = await widget.storage.writeString(
      StorageKeys.themeMode,
      mode.name,
    );
    if (saved && mounted) setState(() => _themeMode = mode);
    return saved;
  }

  /// Al entrar o salir de la sesión se cierran las pantallas apiladas encima
  /// (registro, detalle, etc.): así nada protegido queda visible sin sesión.
  void _onAuthChanged() {
    final isAuthenticated = _auth.isAuthenticated;
    if (_wasAuthenticated != null && _wasAuthenticated != isAuthenticated) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
    _wasAuthenticated = isAuthenticated;
  }

  @override
  void dispose() {
    _auth
      ..removeListener(_onAuthChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: widget.apiClient),
        ChangeNotifierProvider<AuthProvider>.value(value: _auth),
        Provider<StatsRepository>(
          create: (_) => StatsRepository(widget.apiClient),
        ),
        Provider<InspectionsRepository>(
          create: (_) =>
              InspectionsRepository(widget.apiClient, widget.storage),
        ),
      ],
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'SIGSE',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: _themeMode,
        home: _AuthGate(themeMode: _themeMode, onThemeChanged: _changeTheme),
        routes: {AppRoutes.register: (_) => const RegisterPage()},
      ),
    );
  }
}

/// Rutas protegidas: sin sesión solo existen el login y el registro.
class _AuthGate extends StatelessWidget {
  const _AuthGate({required this.themeMode, required this.onThemeChanged});

  final ThemeMode themeMode;
  final Future<bool> Function(ThemeMode) onThemeChanged;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isAuthenticated) {
      return AppShell(themeMode: themeMode, onThemeChanged: onThemeChanged);
    }
    if (auth.isRestoring) {
      return const Scaffold(body: LoadingView());
    }
    return const LoginPage();
  }
}
