import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/models/user.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

enum InspectionField {
  title('Título', limit: 150, required: true),
  description('Descripción', required: true),
  building('Edificio', limit: 120),
  area('Área', limit: 120),
  reference('Referencia', limit: 255),
  latitude('Latitud', bound: 90),
  longitude('Longitud', bound: 180),
  tiltDegrees('Inclinación (°)', bound: 90);

  const InspectionField(
    this.label, {
    this.limit,
    this.bound,
    this.required = false,
  });

  final String label;
  final int? limit;
  final int? bound;
  final bool required;

  String? validate(String? input) {
    final value = input?.trim() ?? '';
    if (value.isEmpty) return required ? 'Campo obligatorio.' : null;
    final max = limit;
    if (max != null && value.length > max) return 'Máximo $max caracteres.';
    if (this == description && utf8.encode(value).length > 65535) {
      return 'Máximo 65 535 bytes en UTF-8.';
    }
    final maxDegrees = bound;
    if (maxDegrees != null) {
      final number = _number(value);
      if (number == null || !number.isFinite || number.abs() > maxDegrees) {
        return 'Ingresa un número entre -$maxDegrees y $maxDegrees.';
      }
    }
    return null;
  }

  Object? parse(String input) {
    final value = input.trim();
    if (value.isEmpty) return null;
    return bound == null ? value : _number(value);
  }

  static double? _number(String value) =>
      double.tryParse(value.replaceAll(',', '.'));
}

bool canEditInspection(User user, Map<String, dynamic> inspection) {
  final status = inspection['status'];
  if (user.isOperator) {
    return const {'pendiente', 'asignada', 'en_proceso'}.contains(status);
  }
  return status == 'pendiente' && inspection['createdBy']['id'] == user.id;
}

String inspectionStatus(Object? status) => switch (status) {
  'en_proceso' => 'En proceso',
  'asignada' => 'Asignada',
  'finalizada' => 'Finalizada',
  'cancelada' => 'Cancelada',
  _ => 'Pendiente',
};

String inspectionError(ApiException error) => switch (error.code) {
  'NETWORK_ERROR' =>
    'No se pudo conectar. Comprueba tu conexión y vuelve a intentar.',
  'TIMEOUT' => 'El servidor tardó demasiado. Comprueba el estado de la inspección antes de reintentar.',
  _ => error.message,
};

class InspectionFormState extends ChangeNotifier {
  InspectionFormState(this.api, {this.inspection, this.handleApiError});

  final ApiClient api;
  final Map<String, dynamic>? inspection;
  final Future<bool> Function(ApiException)? handleApiError;
  bool saving = false;
  Map<String, String> fieldErrors = {};
  String? error;
  bool _disposed = false;

  Map<String, Object?> payload(
    Map<InspectionField, String> inputs,
    int categoryId,
    String priority,
  ) {
    final original = inspection;
    final fields = inputs.map(
      (field, value) => MapEntry(field.name, field.parse(value)),
    );
    return {
      for (final entry in fields.entries)
        if (original == null
            ? entry.value != null
            : entry.value !=
                  (original[entry.key] == '' ? null : original[entry.key]))
          entry.key: entry.value,
      if (original == null || categoryId != original['category']['id'])
        'categoryId': categoryId,
      if (original == null || priority != original['priority'])
        'priority': priority,
    };
  }

  void clearFieldError(String field) {
    if (fieldErrors.remove(field) != null) notifyListeners();
  }

  Future<Map<String, dynamic>?> save(Map<String, Object?> body) async {
    if (saving) return null;
    fieldErrors = {};
    error = null;
    if (body.isEmpty) {
      error = 'No hay cambios para guardar.';
      notifyListeners();
      return null;
    }
    saving = true;
    notifyListeners();
    try {
      final id = inspection?['id'];
      final response = id == null
          ? await api.post('/inspections', body: body)
          : await api.patch('/inspections/$id', body: body);
      final result = response['data'];
      if (result is! Map<String, dynamic>) throw ApiException.invalidResponse();
      return result;
    } on ApiException catch (failure) {
      if (await handleApiError?.call(failure) == true) return null;
      error = inspectionError(failure);
      final details = failure.details;
      if (failure.isValidationError && details is List) {
        for (final detail in details.whereType<Map>()) {
          final path = detail['path'];
          final message = detail['message'];
          if (path is String && message is String) {
            fieldErrors.putIfAbsent(path, () => message);
          }
        }
      }
      if (failure.code == 'INVALID_CATEGORY') {
        fieldErrors['categoryId'] = failure.message;
      }
      return null;
    } finally {
      saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
