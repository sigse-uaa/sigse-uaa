import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sigse/core/storage/storage_keys.dart';
import 'package:sigse/features/auth/data/auth_repository.dart';
import 'package:sigse/features/auth/data/session_store.dart';
import 'package:sigse/features/auth/state/auth_provider.dart';
import 'package:sigse/features/inspections/data/inspections_repository.dart';
import 'package:sigse/features/inspections/state/inspections_provider.dart';

import '../../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('muestra caché primero y la actualiza al recuperar la red', () async {
    final storage = await fakeStorage(savedSession());
    var online = false;
    final api = fakeApi((request) async {
      expect(request.url.queryParameters, {
        'page': '1',
        'limit': '50',
        'status': 'pendiente',
      });
      if (!online) throw http.ClientException('Sin red');
      return jsonResponse({
        'data': [
          {'id': 2},
        ],
      });
    });
    addTearDown(api.close);
    final auth = AuthProvider(
      repository: AuthRepository(api),
      sessionStore: SessionStore(storage),
      apiClient: api,
    );
    addTearDown(auth.dispose);
    await auth.restoreSession();
    final repository = InspectionsRepository(api, storage);
    const filters = {'status': 'pendiente'};
    final previousSync = DateTime.utc(2026, 11, 29);
    await repository.saveCache(demoUser.id, filters, [
      {'id': 1},
    ], previousSync);
    expect(repository.readCache(demoOperator.id), isNull);

    final provider = InspectionsProvider(repository, auth);
    addTearDown(provider.dispose);
    final loading = provider.load(filters);
    expect(provider.rows.single['id'], 1);
    await loading;
    expect(provider.status, InspectionsStatus.offline);
    expect(provider.rows.single['id'], 1);
    expect(provider.syncedAt, previousSync);

    online = true;
    final refreshing = provider.load(filters);
    expect(provider.status, InspectionsStatus.offline);
    await refreshing;
    expect(provider.status, InspectionsStatus.data);
    expect(provider.rows.single['id'], 2);
    expect(repository.readCache(demoUser.id)?.rows.single['id'], 2);
  });

  test('una respuesta tardía no vuelve a guardar la caché al salir', () async {
    final storage = await fakeStorage(savedSession());
    final response = Completer<http.Response>();
    final api = fakeApi((_) => response.future);
    addTearDown(api.close);
    final auth = AuthProvider(
      repository: AuthRepository(api),
      sessionStore: SessionStore(storage),
      apiClient: api,
    );
    addTearDown(auth.dispose);
    await auth.restoreSession();
    final repository = InspectionsRepository(api, storage);
    await repository.saveCache(demoUser.id, {}, [
      {'id': 1},
    ], DateTime.now());
    final provider = InspectionsProvider(repository, auth);
    addTearDown(provider.dispose);
    final loading = provider.load({});

    await auth.logout();
    response.complete(
      jsonResponse({
        'data': [
          {'id': 2},
        ],
      }),
    );
    await loading;
    expect(storage.readJson(StorageKeys.inspectionsCache(demoUser.id)), isNull);
    expect(storage.readString(StorageKeys.lastSync(demoUser.id)), isNull);
  });
}
