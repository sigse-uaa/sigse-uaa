import 'package:flutter_test/flutter_test.dart';
import 'package:sigse/core/network/api_client.dart';
import 'package:sigse/core/network/api_exception.dart';
import 'package:sigse/features/auth/data/auth_repository.dart';
import 'package:sigse/features/auth/data/session_store.dart';
import 'package:sigse/features/auth/state/auth_provider.dart';
import 'package:sigse/features/inspections/state/inspection_form_state.dart';

import '../../support/fakes.dart';

void main() {
  const liveApiUrl = String.fromEnvironment('A2_TEST_API_URL');
  test('crea y edita con una cuenta del seed y la API real', () async {
    final api = ApiClient(baseUrl: liveApiUrl);
    addTearDown(api.close);
    final store = SessionStore(await fakeStorage());
    final auth = AuthProvider(
      repository: AuthRepository(api),
      sessionStore: store,
      apiClient: api,
    );
    addTearDown(auth.dispose);
    await auth.restoreSession();
    expect(await auth.login(demoUser.email, 'SigseDemo2026!'), isTrue);
    final user = auth.user!;
    final sessionId = auth.sessionId;
    Future<bool> handleApiError(ApiException error) =>
        auth.handleApiError(error, sessionId: sessionId);
    final catalog = await api.get('/categories');
    final category = (catalog['data'] as List).first;
    final categoryId = category['id'] as int;
    final creation = InspectionFormState(api, handleApiError: handleApiError);
    addTearDown(creation.dispose);
    final created = await creation.save(
      creation.payload(
        {
          InspectionField.title: 'Prueba A2',
          InspectionField.description:
              'Señal para verificación del formulario.',
          InspectionField.building: 'Edificio A',
        },
        categoryId,
        'media',
      ),
    );
    expect(created, isNotNull, reason: creation.error);
    final saved = created!;
    expect(saved['folio'], matches(RegExp(r'^SIG-\d{4}-\d{5,}$')));
    expect(saved['status'], 'pendiente');
    expect(canEditInspection(user, saved), isTrue);

    final edit = InspectionFormState(
      api,
      inspection: saved,
      handleApiError: handleApiError,
    );
    addTearDown(edit.dispose);
    final updated = await edit.save(
      edit.payload(
        {
          InspectionField.title: 'Prueba A2 editada',
          InspectionField.building: '',
        },
        categoryId,
        'media',
      ),
    );
    expect(updated, isNotNull, reason: edit.error);
    expect(updated!['title'], 'Prueba A2 editada');
    expect(updated['description'], saved['description']);
    expect(updated['building'], isNull);

    await api.patch(
      '/inspections/${saved['id']}/status',
      body: {'status': 'cancelada'},
    );
    expect(await edit.save({'title': 'Cambio fuera de estado'}), isNull);
    expect(edit.error, isNotEmpty);
    expect(auth.isAuthenticated, isTrue);

    api.setToken('token-invalido');
    expect(await edit.save({'title': 'Cambio sin sesión'}), isNull);
    expect(auth.isAuthenticated, isFalse);
    expect(api.token, isNull);
    expect(store.readToken(), isNull);
  }, skip: liveApiUrl.isEmpty);
}
