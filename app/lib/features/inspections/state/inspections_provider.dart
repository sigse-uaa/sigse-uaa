import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../auth/state/auth_provider.dart';
import '../data/inspections_repository.dart';
import 'inspection_form_state.dart';

enum InspectionsStatus { loading, data, empty, error, offline }

class InspectionsProvider extends ChangeNotifier {
  InspectionsProvider(this.repository, this.auth)
    : _sessionId = auth.sessionId,
      _userId = auth.user!.id;

  final InspectionsRepository repository;
  final AuthProvider auth;
  final int _sessionId;
  final int _userId;
  int _request = 0;
  bool _disposed = false;

  InspectionsStatus status = InspectionsStatus.loading;
  List<Map<String, dynamic>> rows = [];
  List<Map<String, dynamic>> categories = [];
  DateTime? syncedAt;
  bool refreshing = false;
  bool cachedFiltersDiffer = false;
  String? error;

  bool get _active => !_disposed && auth.sessionId == _sessionId;

  Future<void> load(Map<String, String> filters) async {
    if (!_active) return;
    final request = ++_request;
    final cache = repository.readCache(_userId);
    rows = cache?.rows ?? [];
    if (status != InspectionsStatus.offline) {
      status = rows.isNotEmpty
          ? InspectionsStatus.data
          : InspectionsStatus.loading;
    }
    refreshing = true;
    cachedFiltersDiffer = cache != null && !mapEquals(cache.filters, filters);
    error = null;
    notifyListeners();

    final sessionId = auth.sessionId;
    try {
      final result = await repository.list(filters);
      if (!_active || request != _request) return;
      rows = result;
      cachedFiltersDiffer = false;
      status = rows.isEmpty ? InspectionsStatus.empty : InspectionsStatus.data;
      syncedAt = DateTime.now();
      try {
        await repository.saveCache(_userId, filters, result, syncedAt!);
      } catch (error) {
        debugPrint('No se pudo guardar la caché de inspecciones: $error');
      }
    } on ApiException catch (failure) {
      await auth.handleApiError(failure, sessionId: sessionId);
      if (!_active || request != _request) return;
      final offline =
          failure.code == 'NETWORK_ERROR' || failure.code == 'TIMEOUT';
      if (offline && cache != null) {
        status = InspectionsStatus.offline;
        syncedAt = cache.syncedAt;
      } else {
        status = InspectionsStatus.error;
        error = inspectionError(failure);
      }
    } finally {
      if (_active && request == _request) {
        refreshing = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadCategories() async {
    if (!_active) return;
    categories = repository.readCategories();
    notifyListeners();
    final sessionId = auth.sessionId;
    try {
      final result = await repository.fetchCategories();
      if (!_active) return;
      categories = result;
      notifyListeners();
      await repository.saveCategories(result);
    } on ApiException catch (failure) {
      await auth.handleApiError(failure, sessionId: sessionId);
    } catch (error) {
      debugPrint('No se pudo guardar la caché de categorías: $error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
