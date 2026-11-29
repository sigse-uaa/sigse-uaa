import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../state/inspection_form_state.dart';

class InspectionFormPage extends StatefulWidget {
  const InspectionFormPage({
    super.key,
    required this.api,
    required this.handleApiError,
    this.inspection,
  });

  final ApiClient api;
  final Future<bool> Function(ApiException) handleApiError;
  final Map<String, dynamic>? inspection;

  @override
  State<InspectionFormPage> createState() => _InspectionFormPageState();
}

class _InspectionFormPageState extends State<InspectionFormPage> {
  final _key = GlobalKey<FormState>();
  late final _controllers = {
    for (final field in InspectionField.values)
      field: TextEditingController(
        text: widget.inspection?[field.name]?.toString(),
      ),
  };
  late int? _categoryId = widget.inspection?['category']['id'] as int?;
  late String _priority = widget.inspection?['priority'] as String? ?? 'media';
  List<Map<String, dynamic>>? _categories;
  String? _catalogError;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() => _catalogError = null);
    try {
      final response = await widget.api.get('/categories');
      final data = response['data'];
      if (data is! List) throw ApiException.invalidResponse();
      final categories = data.cast<Map<String, dynamic>>().toList();
      final original = widget.inspection?['category'] as Map<String, dynamic>?;
      if (original != null &&
          !categories.any((item) => item['id'] == original['id'])) {
        // Retain the historical category while editing unrelated fields.
        categories.insert(0, {
          ...original,
          'name': "${original['name']} (inactiva)",
        });
      }
      if (mounted) setState(() => _categories = categories);
    } on ApiException catch (error) {
      final ended = await widget.handleApiError(error);
      if (mounted && !ended) {
        setState(() => _catalogError = inspectionError(error));
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save(InspectionFormState state) async {
    FocusScope.of(context).unfocus();
    final invalid = _key.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(
        invalid.first.context,
        duration: const Duration(milliseconds: 200),
      );
      return;
    }
    final result = await state.save(
      state.payload(
        {for (final entry in _controllers.entries) entry.key: entry.value.text},
        _categoryId!,
        _priority,
      ),
    );
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (result != null) {
      Navigator.pop(context, result);
    } else if (state.fieldErrors.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final invalid = _key.currentState!.validateGranularly();
        if (invalid.isNotEmpty) {
          Scrollable.ensureVisible(
            invalid.first.context,
            duration: const Duration(milliseconds: 200),
          );
        }
      });
    }
  }

  Widget _field(InspectionField field, InspectionFormState state) {
    return TextFormField(
      controller: _controllers[field],
      enabled: !state.saving,
      maxLines: field == InspectionField.description ? 4 : 1,
      keyboardType: field.bound == null
          ? TextInputType.text
          : const TextInputType.numberWithOptions(decimal: true, signed: true),
      decoration: InputDecoration(
        labelText: field.required ? '${field.label} *' : field.label,
      ),
      validator: field.validate,
      forceErrorText: state.fieldErrors[field.name],
      onChanged: (_) => state.clearFieldError(field.name),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => InspectionFormState(
        widget.api,
        inspection: widget.inspection,
        handleApiError: widget.handleApiError,
      ),
      child: Consumer<InspectionFormState>(
        builder: (context, state, _) {
          final categories = _categories;
          return PopScope(
            canPop: !state.saving,
            child: Scaffold(
              appBar: AppBar(
                title: Text(
                  widget.inspection == null
                      ? 'Nueva inspección'
                      : 'Editar inspección',
                ),
              ),
              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Form(
                    key: _key,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _field(InspectionField.title, state),
                          _field(InspectionField.description, state),
                          if (_catalogError case final error?) ...[
                            Text(error),
                            TextButton(
                              onPressed: _loadCategories,
                              child: const Text('Reintentar categorías'),
                            ),
                          ] else if (categories == null)
                            const LinearProgressIndicator()
                          else ...[
                            DropdownButtonFormField<int>(
                              initialValue: _categoryId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Categoría *',
                              ),
                              items: [
                                for (final category in categories)
                                  DropdownMenuItem(
                                    value: category['id'] as int,
                                    child: Text(
                                      category['name'] as String,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: state.saving
                                  ? null
                                  : (value) {
                                      _categoryId = value;
                                      state.clearFieldError('categoryId');
                                    },
                              validator: (value) => value == null
                                  ? 'Selecciona una categoría activa.'
                                  : null,
                              forceErrorText: state.fieldErrors['categoryId'],
                            ),
                            if (categories.isEmpty)
                              const Text(
                                'No hay categorías activas disponibles.',
                              ),
                          ],
                          DropdownButtonFormField<String>(
                            initialValue: _priority,
                            decoration: const InputDecoration(
                              labelText: 'Prioridad',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'baja',
                                child: Text('Baja'),
                              ),
                              DropdownMenuItem(
                                value: 'media',
                                child: Text('Media'),
                              ),
                              DropdownMenuItem(
                                value: 'alta',
                                child: Text('Alta'),
                              ),
                            ],
                            onChanged: state.saving
                                ? null
                                : (value) {
                                    _priority = value!;
                                    state.clearFieldError('priority');
                                  },
                            forceErrorText: state.fieldErrors['priority'],
                          ),
                          for (final field in InspectionField.values.skip(2))
                            _field(field, state),
                          const SizedBox(height: 24),
                          if (state.error case final error?)
                            Text(
                              error,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          FilledButton(
                            onPressed: state.saving || categories == null
                                ? null
                                : () => _save(state),
                            child: Text(
                              state.saving
                                  ? 'Guardando…'
                                  : 'Guardar inspección',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
