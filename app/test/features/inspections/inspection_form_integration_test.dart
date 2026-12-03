import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sigse/core/network/api_client.dart';
import 'package:sigse/core/network/api_exception.dart';
import 'package:sigse/features/auth/data/auth_repository.dart';
import 'package:sigse/features/auth/data/session_store.dart';
import 'package:sigse/features/auth/state/auth_provider.dart';
import 'package:sigse/features/inspections/data/inspection_photo.dart';
import 'package:sigse/features/inspections/state/inspection_form_state.dart';
import 'package:sigse/features/inspections/state/inspection_submission.dart';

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
    final photo = await InspectionPhoto.read(
      XFile.fromData(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jfZkAAAAASUVORK5CYII=',
        ),
        name: 'senal.png',
        path: 'senal.png',
      ),
    );
    final submission = InspectionSubmission(api, handleApiError);
    final created = await submission.submit(
      save: () => creation.save(
        creation.payload(
          {
            InspectionField.title: 'Prueba A2',
            InspectionField.description:
                'Señal para verificación del formulario.',
            InspectionField.building: 'Edificio A',
            InspectionField.latitude: '21.88',
            InspectionField.longitude: '-102.3',
            InspectionField.tiltDegrees: '12.5',
          },
          categoryId,
          'media',
        ),
      ),
      photo: photo,
      description: 'Evidencia A3',
    );
    expect(
      created,
      isNotNull,
      reason: creation.error ?? submission.uploadError,
    );
    final saved = created!;
    expect(saved['folio'], matches(RegExp(r'^SIG-\d{4}-\d{5,}$')));
    expect(saved['status'], 'pendiente');
    expect(canEditInspection(user, saved), isTrue);
    final detail =
        (await api.get('/inspections/${saved['id']}'))['data'] as Map;
    expect(detail['latitude'], 21.88);
    expect(detail['longitude'], -102.3);
    expect(detail['tiltDegrees'], 12.5);
    final evidence = (detail['evidences'] as List).single as Map;
    expect(evidence['description'], 'Evidencia A3');
    final filePath = evidence['filePath'] as String;
    expect(await api.downloadFile(filePath), photo.bytes);
    final anonymous = ApiClient(baseUrl: liveApiUrl);
    addTearDown(anonymous.close);
    await expectLater(
      anonymous.downloadFile(filePath),
      throwsA(
        isA<ApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          401,
        ),
      ),
    );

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
