import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/user.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../auth/state/auth_provider.dart';
import '../data/inspection_status_repository.dart';
import '../data/inspections_repository.dart';
import '../state/inspection_form_state.dart';
import '../state/inspection_status_actions.dart';
import '../state/inspections_provider.dart';
import 'inspection_actions.dart';
import 'inspection_detail_page.dart';
import 'inspection_form_page.dart';

class InspectionListPage extends StatelessWidget {
  const InspectionListPage({
    super.key,
    this.initialFilters = const {},
    this.title = 'Inspecciones',
    this.swipeToCancel = false,
  });

  final Map<String, String> initialFilters;
  final String title;

  /// En el panel del operador, deslizar una tarjeta la cancela.
  final bool swipeToCancel;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) {
        final provider = InspectionsProvider(
          context.read<InspectionsRepository>(),
          context.read<AuthProvider>(),
        );
        provider.load({...initialFilters});
        provider.loadCategories();
        return provider;
      },
      child: _InspectionList(
        initialFilters: initialFilters,
        title: title,
        swipeToCancel: swipeToCancel,
      ),
    );
  }
}

class _InspectionList extends StatefulWidget {
  const _InspectionList({
    required this.initialFilters,
    required this.title,
    required this.swipeToCancel,
  });

  final Map<String, String> initialFilters;
  final String title;
  final bool swipeToCancel;

  @override
  State<_InspectionList> createState() => _InspectionListState();
}

class _InspectionListState extends State<_InspectionList> {
  static const _statuses = [
    'pendiente',
    'asignada',
    'en_proceso',
    'finalizada',
    'cancelada',
  ];
  static const _priorities = {'baja': 'Baja', 'media': 'Media', 'alta': 'Alta'};

  late final _filters = {...widget.initialFilters};
  Timer? _searchTimer;
  bool _editing = false;

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() {
    _searchTimer?.cancel();
    return context.read<InspectionsProvider>().load({..._filters});
  }

  Future<void> _refresh() {
    return Future.wait([
      _load(),
      context.read<InspectionsProvider>().loadCategories(),
    ]);
  }

  void _changeFilter(String key, String? value) {
    setState(() {
      if (value == null || value.isEmpty) {
        _filters.remove(key);
      } else {
        _filters[key] = value;
      }
    });
    _searchTimer?.cancel();
    if (key == 'q') {
      _searchTimer = Timer(const Duration(milliseconds: 350), _load);
    } else {
      _load();
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit(int id) async {
    final auth = context.read<AuthProvider>();
    final api = context.read<ApiClient>();
    final sessionId = auth.sessionId;
    setState(() => _editing = true);
    try {
      final response = await api.get('/inspections/$id');
      if (!mounted || auth.sessionId != sessionId) return;
      final detail = response['data'];
      if (detail is! Map<String, dynamic>) {
        throw ApiException.invalidResponse();
      }
      if (!canEditInspection(auth.user!, detail)) {
        _showMessage('Esta inspección ya no se puede editar.');
        await _load();
        return;
      }
      await _openForm(inspection: detail);
    } on ApiException catch (error) {
      final ended = await auth.handleApiError(error, sessionId: sessionId);
      if (mounted && !ended && auth.sessionId == sessionId) {
        _showMessage(inspectionError(error));
      }
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _openForm({Map<String, dynamic>? inspection}) async {
    final auth = context.read<AuthProvider>();
    final sessionId = auth.sessionId;
    final api = context.read<ApiClient>();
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
    _showMessage(
      '$action ${saved['folio']} · ${inspectionStatus(saved['status'])}',
    );
    await _load();
  }

  String _summary(Map<String, dynamic> row) {
    final priority = _priorities[row['priority']] ?? row['priority'];
    final category = row['category']['name'];
    final date = DateTime.tryParse('${row['createdAt']}');
    final formatted = date == null ? 'Sin fecha' : _formatDate(date);
    return "${row['folio']} · ${inspectionStatus(row['status'])}\n"
        "$priority · $category · $formatted";
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year}';
  }

  Future<void> _openDetail(Map<String, dynamic> row) async {
    final api = context.read<ApiClient>();
    final auth = context.read<AuthProvider>();
    final sessionId = auth.sessionId;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InspectionDetailPage(
          api: api,
          id: row['id'] as int,
          title: '${row['title']}',
          handleApiError: (error) =>
              auth.handleApiError(error, sessionId: sessionId),
          // Puede llegar con el detalle ya cerrado: se recarga en ese momento.
          onChanged: () {
            if (mounted && auth.sessionId == sessionId) _load();
          },
        ),
      ),
    );
  }

  /// Siempre devuelve `false`: la tarjeta regresa a su lugar y la recarga
  /// muestra el estado real (cancelada o sin cambios si la API lo rechazó).
  Future<bool> _cancelBySwipe(Map<String, dynamic> row) async {
    final auth = context.read<AuthProvider>();
    final repository = InspectionStatusRepository(context.read<ApiClient>());
    final sessionId = auth.sessionId;
    final body = await showCancelInspectionDialog(context, '${row['folio']}');
    if (body == null || !mounted) return false;
    try {
      final updated = await repository.changeStatus(row['id'] as int, body);
      if (!mounted || auth.sessionId != sessionId) return false;
      _showMessage(
        '${updated['folio']} · ${inspectionStatus(updated['status'])}',
      );
      await _load();
    } on ApiException catch (error) {
      final ended = await auth.handleApiError(error, sessionId: sessionId);
      if (!mounted || ended || auth.sessionId != sessionId) return false;
      _showMessage(statusChangeError(error));
      if (error.statusCode != null) await _load();
    }
    return false;
  }

  Widget _swipeToCancel(Map<String, dynamic> row, Widget card) {
    final colors = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey('cancel-${row['id']}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _cancelBySwipe(row),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        color: colors.errorContainer,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cancel_outlined, color: colors.onErrorContainer),
            const SizedBox(width: 8),
            Text('Cancelar', style: TextStyle(color: colors.onErrorContainer)),
          ],
        ),
      ),
      child: card,
    );
  }

  Widget _card(User user, Map<String, dynamic> row) {
    final card = Card(
      child: ListTile(
        title: Hero(
          tag: 'inspection-${row['id']}',
          child: Material(
            type: MaterialType.transparency,
            child: Text('${row['title']}'),
          ),
        ),
        subtitle: Text(_summary(row)),
        isThreeLine: true,
        onTap: () => _openDetail(row),
        trailing: canEditInspection(user, row)
            ? IconButton(
                tooltip: 'Editar ${row['folio']}',
                icon: const Icon(Icons.edit_outlined),
                onPressed: _editing ? null : () => _edit(row['id'] as int),
              )
            : null,
      ),
    );
    return widget.swipeToCancel && canCancelInspection(user, row)
        ? _swipeToCancel(row, card)
        : card;
  }

  Widget _dropdown(
    String key,
    String label,
    Map<String, String> options, {
    String defaultValue = '',
  }) {
    final value = _filters[key];
    return SizedBox(
      width: 200,
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            isExpanded: true,
            isDense: true,
            value: options.containsKey(value) ? value : defaultValue,
            items: [
              if (defaultValue.isEmpty)
                const DropdownMenuItem(value: '', child: Text('Todos')),
              for (final entry in options.entries)
                DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => _changeFilter(key, value),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    final list = context.watch<InspectionsProvider>();
    final syncedAt = list.syncedAt;
    final offline = list.status == InspectionsStatus.offline;
    final categories = {
      for (final category in list.categories)
        '${category['id']}': '${category['name']}',
    };
    for (final row in list.rows) {
      final category = row['category'];
      categories.putIfAbsent('${category['id']}', () => '${category['name']}');
    }
    final selectedCategory = _filters['categoryId'];
    if (selectedCategory != null) {
      categories.putIfAbsent(
        selectedCategory,
        () => 'Categoría #$selectedCategory',
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (widget.swipeToCancel)
                const Text(
                  'Toca una inspección para asignarla, iniciarla o '
                  'finalizarla. Desliza una tarjeta a la izquierda para '
                  'cancelarla.',
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _editing ? null : _openForm,
                icon: const Icon(Icons.add),
                label: const Text('Nueva inspección'),
              ),
              if (offline && syncedAt != null)
                ListTile(
                  leading: const Icon(Icons.cloud_off_outlined),
                  title: Text(
                    'Sin conexión · datos del ${_formatDate(syncedAt)}',
                  ),
                  subtitle: list.cachedFiltersDiffer
                      ? const Text(
                          'Se muestran los últimos resultados guardados.',
                        )
                      : null,
                ),
              if (!offline && list.cachedFiltersDiffer && list.rows.isNotEmpty)
                const Text('Se muestran los últimos resultados guardados.'),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: _filters['q'],
                maxLength: 150,
                decoration: const InputDecoration(
                  labelText: 'Buscar inspecciones',
                  prefixIcon: Icon(Icons.search),
                  counterText: '',
                ),
                onChanged: (value) => _changeFilter('q', value.trim()),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _dropdown('status', 'Estado', {
                    for (final status in _statuses)
                      status: inspectionStatus(status),
                  }),
                  _dropdown('priority', 'Prioridad', _priorities),
                  _dropdown('categoryId', 'Categoría', categories),
                  _dropdown('sort', 'Ordenar por', const {
                    'createdAt': 'Fecha de creación',
                    'updatedAt': 'Última actualización',
                    'priority': 'Prioridad',
                  }, defaultValue: 'createdAt'),
                  _dropdown('order', 'Dirección', const {
                    'desc': 'Descendente',
                    'asc': 'Ascendente',
                  }, defaultValue: 'desc'),
                  if (user.isOperator) ...[
                    FilterChip(
                      label: const Text('Creadas por mí'),
                      selected: _filters['mine'] == 'true',
                      onSelected: (value) =>
                          _changeFilter('mine', value ? 'true' : null),
                    ),
                    FilterChip(
                      label: const Text('Asignadas a mí'),
                      selected: _filters['assignedToMe'] == 'true',
                      onSelected: (value) =>
                          _changeFilter('assignedToMe', value ? 'true' : null),
                    ),
                  ],
                ],
              ),
              TextButton.icon(
                onPressed: list.refreshing ? null : _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Actualizar inspecciones'),
              ),
              if (list.status == InspectionsStatus.loading)
                const LoadingView()
              else if (list.refreshing)
                const LinearProgressIndicator(),
              if (list.status == InspectionsStatus.error)
                ErrorView(message: list.error!, onRetry: _refresh),
              if (list.status == InspectionsStatus.empty ||
                  offline && list.rows.isEmpty)
                const EmptyState(
                  icon: Icons.fact_check_outlined,
                  title: 'Sin inspecciones',
                  message: 'No hay resultados para mostrar.',
                ),
              for (final row in list.rows) _card(user, row),
            ],
          ),
        ),
      ),
    );
  }
}
