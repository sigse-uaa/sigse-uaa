import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/state/auth_provider.dart';
import '../../home/presentation/home_page.dart';
import '../../inspections/presentation/inspection_list_page.dart';
import '../../profile/presentation/profile_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
  });

  final ThemeMode themeMode;
  final Future<bool> Function(ThemeMode) onThemeChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _home = NavigationDestination(
    icon: Icon(Icons.home_outlined),
    selectedIcon: Icon(Icons.home),
    label: 'Inicio',
  );
  static const _inspections = NavigationDestination(
    icon: Icon(Icons.fact_check_outlined),
    selectedIcon: Icon(Icons.fact_check),
    label: 'Inspecciones',
  );
  static const _panel = NavigationDestination(
    icon: Icon(Icons.admin_panel_settings_outlined),
    selectedIcon: Icon(Icons.admin_panel_settings),
    label: 'Panel',
  );
  static const _profile = NavigationDestination(
    icon: Icon(Icons.person_outline),
    selectedIcon: Icon(Icons.person),
    label: 'Perfil',
  );

  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 720;
    final isOperator = context.select<AuthProvider, bool>(
      (auth) => auth.user?.isOperator ?? false,
    );
    // El panel del operador solo existe para el rol operador.
    final destinations = [
      _home,
      _inspections,
      if (isOperator) _panel,
      _profile,
    ];
    final selected =
        destinations[_selectedIndex.clamp(0, destinations.length - 1)];
    final body = switch (selected) {
      _home => const HomePage(),
      // Claves distintas: cada pestaña crea su propio listado y filtros.
      _inspections => const InspectionListPage(key: ValueKey('inspections')),
      _panel => const InspectionListPage(
        key: ValueKey('panel'),
        title: 'Panel del operador',
        swipeToCancel: true,
      ),
      _ => ProfilePage(
        themeMode: widget.themeMode,
        onThemeChanged: widget.onThemeChanged,
      ),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('SIGSE'),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: destinations.indexOf(selected),
                  onDestinationSelected: _onDestinationSelected,
                  labelType: NavigationRailLabelType.all,
                  destinations: destinations
                      .map(
                        (destination) => NavigationRailDestination(
                          icon: destination.icon,
                          selectedIcon: destination.selectedIcon,
                          label: Text(destination.label),
                        ),
                      )
                      .toList(),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: destinations.indexOf(selected),
              onDestinationSelected: _onDestinationSelected,
              destinations: destinations,
            ),
    );
  }

  void _onDestinationSelected(int index) {
    setState(() => _selectedIndex = index);
  }
}
