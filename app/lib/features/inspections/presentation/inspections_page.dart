import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/state/auth_provider.dart';
import 'inspection_form_page.dart';
import '../state/inspection_form_state.dart';

/// Listado temporal hasta D3 (#11), que conservará las acciones de crear y editar.
class InspectionsPage extends StatefulWidget {
  const InspectionsPage({super.key});

  @override
  State<InspectionsPage> createState() => _InspectionsPageState();
}

class _InspectionsPageState extends State<InspectionsPage> {
  ApiClient get _api => context.read<ApiClient>();

  List<Map<String, dynamic>> _rows = [];
  int _page = 1;
  int _totalPages = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _request(() => _loadPage(1));
  }

  Future<void> _request(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();
    final sessionId = auth.sessionId;
    try {
      await action();
    } on ApiException catch (error) {
      final ended = await auth.handleApiError(error, sessionId: sessionId);
      if (mounted && !ended) setState(() => _error = inspectionError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadPage(int page) async {
    final response = await _api.get('/inspections', query: {'page': '$page'});
    if (!mounted) return;
    setState(() {
      _rows = (response['data'] as List).cast<Map<String, dynamic>>();
      _totalPages = response['pagination']['totalPages'] as int;
      _page = page;
    });
  }

  Future<void> _edit(int id) async {
    Map<String, dynamic>? inspection;
    await _request(() async {
      final response = await _api.get('/inspections/$id');
      if (!mounted) return;
      final detail = response['data'] as Map<String, dynamic>;
      final user = context.read<AuthProvider>().user;
      if (user == null) return;
      if (!canEditInspection(user, detail)) {
        setState(() => _error = 'Esta inspección ya no se puede editar.');
        await _loadPage(_page);
        return;
      }
      inspection = detail;
    });
    if (mounted && inspection != null) await _openForm(inspection: inspection);
  }

  Future<void> _openForm({Map<String, dynamic>? inspection}) async {
    final auth = context.read<AuthProvider>();
    final sessionId = auth.sessionId;
    final api = _api;
    final saved = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => InspectionFormPage(
          api: api,
          inspection: inspection,
          handleApiError: (error) =>
              auth.handleApiError(error, sessionId: sessionId),
        ),
      ),
    );
    if (!mounted || saved == null || auth.sessionId != sessionId) return;
    final action = inspection == null ? 'Creada' : 'Actualizada';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$action ${saved['folio']} · ${inspectionStatus(saved['status'])}',
        ),
      ),
    );
    await _request(() => _loadPage(inspection == null ? 1 : _page));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Inspecciones',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _openForm,
              icon: const Icon(Icons.add),
              label: const Text('Nueva inspección'),
            ),
            if (!_busy && _rows.isEmpty && _error == null)
              const ListTile(title: Text('Aún no hay inspecciones.')),
            for (final row in _rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(row['title'] as String),
                subtitle: Text(
                  "${row['folio']} · ${inspectionStatus(row['status'])}",
                ),
                trailing: canEditInspection(user, row)
                    ? IconButton(
                        tooltip: 'Editar ${row['folio']}',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: _busy ? null : () => _edit(row['id'] as int),
                      )
                    : null,
              ),
            if (_totalPages > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Página anterior',
                    onPressed: _busy || _page <= 1
                        ? null
                        : () => _request(() => _loadPage(_page - 1)),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('$_page / $_totalPages'),
                  IconButton(
                    tooltip: 'Página siguiente',
                    onPressed: _busy || _page >= _totalPages
                        ? null
                        : () => _request(() => _loadPage(_page + 1)),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            if (_busy) const LinearProgressIndicator(),
            if (_error case final error?) ...[
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              TextButton(
                onPressed: () => _request(() => _loadPage(_page)),
                child: const Text('Actualizar inspecciones'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
