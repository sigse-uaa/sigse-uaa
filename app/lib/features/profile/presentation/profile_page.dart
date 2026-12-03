import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/user.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../auth/presentation/auth_validators.dart';
import '../../auth/state/auth_provider.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
  });

  final ThemeMode themeMode;
  final Future<bool> Function(ThemeMode) onThemeChanged;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  User? _profile;
  String? _loadError;
  String? _nameError;
  bool _savingName = false;
  bool _savingTheme = false;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  User _readUser(Map<String, dynamic> response) {
    final json = response['user'];
    if (json is! Map<String, dynamic>) throw ApiException.invalidResponse();
    return User.fromJson(json);
  }

  Future<void> _loadProfile() async {
    final auth = context.read<AuthProvider>();
    final api = context.read<ApiClient>();
    final sessionId = auth.sessionId;
    try {
      final user = _readUser(await api.get('/users/me'));
      if (!mounted || auth.sessionId != sessionId) return;
      _name.text = user.name;
      setState(() => _profile = user);
    } on ApiException catch (error) {
      await auth.handleApiError(error, sessionId: sessionId);
      if (mounted && auth.sessionId == sessionId) {
        setState(() => _loadError = error.message);
      }
    }
  }

  Future<void> _saveName() async {
    if (_savingName || _signingOut) return;
    setState(() => _nameError = null);
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final api = context.read<ApiClient>();
    final sessionId = auth.sessionId;
    setState(() => _savingName = true);
    try {
      final response = await api.patch(
        '/users/me',
        body: {'name': _name.text.trim()},
      );
      if (auth.sessionId != sessionId) return;
      final user = _readUser(response);
      await auth.updateUser(user);
      if (!mounted || auth.sessionId != sessionId) return;
      _name.text = user.name;
      setState(() => _profile = user);
      _showMessage('Nombre actualizado.');
    } on ApiException catch (error) {
      await auth.handleApiError(error, sessionId: sessionId);
      if (!mounted || auth.sessionId != sessionId) return;
      if (error.isValidationError) {
        var message = error.message;
        final details = error.details;
        if (details is List) {
          for (final detail in details.whereType<Map>()) {
            if (detail['path'] == 'name' && detail['message'] is String) {
              message = detail['message'] as String;
              break;
            }
          }
        }
        setState(() => _nameError = message);
      } else {
        _showMessage(error.message);
      }
    } catch (_) {
      if (mounted && auth.sessionId == sessionId) {
        _showMessage('No se pudo guardar el nombre en este dispositivo.');
      }
    } finally {
      if (mounted) setState(() => _savingName = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _changeTheme(ThemeMode? mode) async {
    if (mode == null || mode == widget.themeMode || _savingTheme) return;
    setState(() => _savingTheme = true);
    try {
      final saved = await widget.onThemeChanged(mode);
      if (mounted && !saved) _showMessage('No se pudo guardar el tema.');
    } catch (_) {
      if (mounted) _showMessage('No se pudo guardar el tema.');
    } finally {
      if (mounted) setState(() => _savingTheme = false);
    }
  }

  Widget _profileFields() {
    final user = _profile;
    if (user == null) {
      final error = _loadError;
      if (error == null) return const LoadingView(message: 'Cargando perfil…');
      return ErrorView(
        message: error,
        onRetry: () {
          setState(() => _loadError = null);
          _loadProfile();
        },
      );
    }

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Correo: ${user.email}'),
          Text('Rol: ${user.isOperator ? 'Operador' : 'Usuario'}'),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            decoration: InputDecoration(
              labelText: 'Nombre',
              errorText: _nameError,
            ),
            validator: AuthValidators.name,
            enabled: !_savingName && !_signingOut,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _savingName || _signingOut ? null : _saveName,
            child: Text(_savingName ? 'Guardando…' : 'Guardar nombre'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Mi perfil', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 16),
        _profileFields(),
        const SizedBox(height: 24),
        InputDecorator(
          decoration: const InputDecoration(labelText: 'Tema'),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<ThemeMode>(
              value: widget.themeMode,
              isExpanded: true,
              isDense: true,
              items: const [
                DropdownMenuItem(
                  value: ThemeMode.system,
                  child: Text('Sistema'),
                ),
                DropdownMenuItem(value: ThemeMode.light, child: Text('Claro')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('Oscuro')),
              ],
              onChanged: _savingTheme || _signingOut ? null : _changeTheme,
            ),
          ),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: _signingOut || _savingName
              ? null
              : () {
                  setState(() => _signingOut = true);
                  context.read<AuthProvider>().logout();
                },
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }
}
