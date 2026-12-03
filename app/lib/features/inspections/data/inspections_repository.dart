import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/local_storage.dart';
import '../../../core/storage/storage_keys.dart';

class InspectionsRepository {
  InspectionsRepository(this.api, this.storage);

  final ApiClient api;
  final LocalStorage storage;

  Future<List<Map<String, dynamic>>> list(Map<String, String> filters) async {
    final response = await api.get(
      '/inspections',
      query: {...filters, 'page': '1', 'limit': '50'},
    );
    return _rows(response['data']) ?? (throw ApiException.invalidResponse());
  }

  Future<List<Map<String, dynamic>>> fetchCategories() async {
    final response = await api.get('/categories');
    return _rows(response['data']) ?? (throw ApiException.invalidResponse());
  }

  List<Map<String, dynamic>> readCategories() =>
      _rows(storage.readJson(StorageKeys.categoriesCache)) ?? [];

  Future<void> saveCategories(List<Map<String, dynamic>> categories) =>
      storage.writeJson(StorageKeys.categoriesCache, categories);

  ({
    List<Map<String, dynamic>> rows,
    Map<String, String> filters,
    DateTime syncedAt,
  })?
  readCache(int userId) {
    final cache = storage.readMap(StorageKeys.inspectionsCache(userId));
    final rows = _rows(cache?['data']);
    final filters = cache?['filters'];
    final timestamp = storage.readString(StorageKeys.lastSync(userId));
    final syncedAt = DateTime.tryParse(timestamp ?? '');
    if (rows == null || filters is! Map<String, dynamic> || syncedAt == null) {
      return null;
    }
    if (filters.values.any((value) => value is! String)) return null;
    return (
      rows: rows,
      filters: Map<String, String>.from(filters),
      syncedAt: syncedAt,
    );
  }

  Future<void> saveCache(
    int userId,
    Map<String, String> filters,
    List<Map<String, dynamic>> rows,
    DateTime syncedAt,
  ) async {
    await Future.wait([
      storage.writeJson(StorageKeys.inspectionsCache(userId), {
        'data': rows,
        'filters': filters,
      }),
      storage.writeString(
        StorageKeys.lastSync(userId),
        syncedAt.toIso8601String(),
      ),
    ]);
  }

  static List<Map<String, dynamic>>? _rows(Object? data) {
    if (data is! List || data.any((item) => item is! Map<String, dynamic>)) {
      return null;
    }
    return List<Map<String, dynamic>>.from(data);
  }
}
