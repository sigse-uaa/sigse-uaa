import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/loading_view.dart';
import '../../auth/state/auth_provider.dart';
import '../data/inspection_status_repository.dart';
import '../state/inspection_form_state.dart';
import '../state/inspection_status_actions.dart';

/// Acciones del ciclo de vida que el detalle muestra según el estado y el rol.
class InspectionActions extends StatefulWidget {
  const InspectionActions({
    super.key,
    required this.api,
    required this.inspection,
    required this.handleApiError,
    required this.onChanged,
    this.enabled = true,
  });

  final ApiClient api;
  final Map<String, dynamic> inspection;
  final Future<bool> Function(ApiException) handleApiError;

  /// Se llama cuando el estado pudo cambiar, para recargar el detalle.
  final VoidCallback onChanged;

  final bool enabled;

  @override
  State<InspectionActions> createState() => _InspectionActionsState();
}

class _InspectionActionsState extends State<InspectionActions> {
  late final _repository = InspectionStatusRepository(widget.api);
  bool _busy = false;

  Future<Map<String, Object>?> _requestBody(InspectionAction action) async {
    final folio = '${widget.inspection['folio']}';
    return switch (action) {
      InspectionAction.assign => showDialog<Map<String, Object>>(
        context: context,
        builder: (_) => _AssignDialog(
          repository: _repository,
          handleApiError: widget.handleApiError,
        ),
      ),
      InspectionAction.start => {'status': action.status},
      InspectionAction.finish => showDialog<Map<String, Object>>(
        context: context,
        builder: (_) => const _FinishDialog(),
      ),
      InspectionAction.cancel => showCancelInspectionDialog(context, folio),
    };
  }

  Future<void> _run(InspectionAction action) async {
    if (_busy || !widget.enabled) return;
    final body = await _requestBody(action);
    if (body == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final updated = await _repository.changeStatus(
        widget.inspection['id'] as int,
        body,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${updated['folio']} · ${inspectionStatus(updated['status'])}',
          ),
        ),
      );
      widget.onChanged();
    } on ApiException catch (error) {
      if (await widget.handleApiError(error)) return;
      messenger.showSnackBar(SnackBar(content: Text(statusChangeError(error))));
      // Si el servidor respondió, el estado pudo cambiar: se recarga.
      if (error.statusCode != null) widget.onChanged();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    final actions = inspectionActions(user, widget.inspection);
    if (actions.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Acciones', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final action in actions) _button(action)],
          ),
          if (_busy) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }

  Widget _button(InspectionAction action) {
    final onPressed = _busy || !widget.enabled ? null : () => _run(action);
    final label = Text(action.label);
    return switch (action) {
      InspectionAction.assign => FilledButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: label,
      ),
      InspectionAction.start => FilledButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.play_arrow),
        label: label,
      ),
      InspectionAction.finish => FilledButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.task_alt),
        label: label,
      ),
      InspectionAction.cancel => OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.error,
        ),
        icon: const Icon(Icons.cancel_outlined),
        label: label,
      ),
    };
  }
}

/// Estado con transición animada al cambiar.
class InspectionStatusBadge extends StatelessWidget {
  const InspectionStatusBadge({super.key, required this.status});

  final Object? status;

  @override
  Widget build(BuildContext context) {
    final icon = switch (status) {
      'asignada' => Icons.assignment_ind_outlined,
      'en_proceso' => Icons.build_outlined,
      'finalizada' => Icons.check_circle_outline,
      'cancelada' => Icons.cancel_outlined,
      _ => Icons.schedule,
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: animation, child: child),
        ),
        child: Chip(
          key: ValueKey(status),
          avatar: Icon(icon, size: 18),
          label: Text(inspectionStatus(status)),
        ),
      ),
    );
  }
}

/// Confirmación para cancelar, con comentario opcional. Devuelve el cuerpo de
/// `PATCH /inspections/:id/status` o `null` si el usuario se arrepiente.
Future<Map<String, Object>?> showCancelInspectionDialog(
  BuildContext context,
  String folio,
) {
  return showDialog<Map<String, Object>>(
    context: context,
    builder: (_) => _CancelDialog(folio: folio),
  );
}

class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.folio});

  final String folio;

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('¿Cancelar ${widget.folio}?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Una inspección cancelada ya no se puede reabrir.'),
          const SizedBox(height: 12),
          TextField(
            controller: _comment,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Comentario (opcional)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Volver'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () {
            final comment = _comment.text.trim();
            Navigator.of(context).pop(<String, Object>{
              'status': InspectionAction.cancel.status,
              if (comment.isNotEmpty) 'comment': comment,
            });
          },
          child: const Text('Cancelar inspección'),
        ),
      ],
    );
  }
}

class _AssignDialog extends StatefulWidget {
  const _AssignDialog({required this.repository, required this.handleApiError});

  final InspectionStatusRepository repository;
  final Future<bool> Function(ApiException) handleApiError;

  @override
  State<_AssignDialog> createState() => _AssignDialogState();
}

class _AssignDialogState extends State<_AssignDialog> {
  late Future<List<Map<String, dynamic>>> _operators = _load();
  int? _selected;

  Future<List<Map<String, dynamic>>> _load() async {
    try {
      return await widget.repository.activeOperators();
    } on ApiException catch (error) {
      await widget.handleApiError(error);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Asignar inspección'),
      content: FutureBuilder<List<Map<String, dynamic>>>(
        future: _operators,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox(height: 80, child: LoadingView());
          }
          final operators = snapshot.data;
          if (operators == null) {
            final error = snapshot.error;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error is ApiException
                      ? inspectionError(error)
                      : 'No se pudieron cargar los operadores.',
                ),
                TextButton.icon(
                  onPressed: () => setState(() {
                    _operators = _load();
                  }),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            );
          }
          if (operators.isEmpty) {
            return const Text('No hay operadores activos.');
          }
          return DropdownButtonFormField<int>(
            initialValue: _selected,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Operador'),
            items: [
              for (final operator in operators)
                DropdownMenuItem(
                  value: operator['id'] as int,
                  child: Text(
                    '${operator['name']}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => setState(() => _selected = value),
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Volver'),
        ),
        FilledButton(
          onPressed: _selected == null
              ? null
              : () => Navigator.of(context).pop(<String, Object>{
                  'status': InspectionAction.assign.status,
                  'assignedTo': _selected!,
                }),
          child: const Text('Asignar'),
        ),
      ],
    );
  }
}

class _FinishDialog extends StatefulWidget {
  const _FinishDialog();

  @override
  State<_FinishDialog> createState() => _FinishDialogState();
}

class _FinishDialogState extends State<_FinishDialog> {
  final _reviewResult = TextEditingController();
  String? _finalCondition;

  @override
  void dispose() {
    _reviewResult.dispose();
    super.dispose();
  }

  bool get _valid =>
      isValidReviewResult(_reviewResult.text) && _finalCondition != null;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Finalizar inspección'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(finalizationRule),
            const SizedBox(height: 12),
            TextField(
              controller: _reviewResult,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Resultado de la revisión *',
                helperText:
                    '${_reviewResult.text.trim().length}/'
                    '$minReviewResultLength caracteres mínimos',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _finalCondition,
              decoration: const InputDecoration(labelText: 'Condición final *'),
              items: [
                for (final entry in finalConditions.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) => setState(() => _finalCondition = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Volver'),
        ),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.of(context).pop(<String, Object>{
                  'status': InspectionAction.finish.status,
                  'reviewResult': _reviewResult.text.trim(),
                  'finalCondition': _finalCondition!,
                })
              : null,
          child: const Text('Finalizar'),
        ),
      ],
    );
  }
}
