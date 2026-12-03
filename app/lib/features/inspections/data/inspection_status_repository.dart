import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

/// Cambios de estado de una inspección y operadores a quienes asignarla.
class InspectionStatusRepository {
  const InspectionStatusRepository(this.api);

  final ApiClient api;

  /// La API solo devuelve usuarios activos.
  Future<List<Map<String, dynamic>>> activeOperators() async {
    final response = await api.get('/users', query: const {'role': 'operador'});
    final data = response['data'];
    if (data is! List || data.any((item) => item is! Map<String, dynamic>)) {
      throw ApiException.invalidResponse();
    }
    return List<Map<String, dynamic>>.from(data);
  }

  Future<Map<String, dynamic>> changeStatus(
    int id,
    Map<String, Object> body,
  ) async {
    final response = await api.patch('/inspections/$id/status', body: body);
    final data = response['data'];
    if (data is! Map<String, dynamic>) throw ApiException.invalidResponse();
    return data;
  }
}
