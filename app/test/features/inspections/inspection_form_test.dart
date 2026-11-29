import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sigse/core/models/user.dart';
import 'package:sigse/core/network/api_client.dart';
import 'package:sigse/features/inspections/presentation/inspection_form_page.dart';
import 'package:sigse/features/inspections/state/inspection_form_state.dart';

const inspection = <String, dynamic>{
  'id': 42,
  'folio': 'SIG-2026-00042',
  'status': 'pendiente',
  'category': {'id': 1, 'name': 'Evacuación'},
  'createdBy': {'id': 7},
  'priority': 'media',
  'title': 'Señal dañada',
  'building': 'Edificio A',
  'latitude': 21,
};

http.Response jsonResponse(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('valida campos obligatorios, límites UTF-8 y grados', () {
    expect(InspectionField.title.validate('  '), isNotNull);
    expect(InspectionField.title.validate('a' * 150), isNull);
    expect(InspectionField.title.validate('a' * 151), isNotNull);
    expect(InspectionField.description.validate('é' * 32768), isNotNull);
    expect(InspectionField.reference.validate('a' * 256), isNotNull);
    expect(InspectionField.longitude.validate('-180'), isNull);
    expect(InspectionField.latitude.validate('90,01'), isNotNull);
    expect(InspectionField.tiltDegrees.validate('NaN'), isNotNull);
    expect(InspectionField.tiltDegrees.validate(''), isNull);
  });

  test('comprueba propiedad, rol y estado', () {
    const owner = User(id: 7, name: '', email: '', role: 'usuario');
    const other = User(id: 8, name: '', email: '', role: 'usuario');
    const operator = User(id: 8, name: '', email: '', role: 'operador');
    expect(canEditInspection(owner, inspection), isTrue);
    expect(canEditInspection(other, inspection), isFalse);
    expect(
      canEditInspection(owner, {...inspection, 'status': 'asignada'}),
      isFalse,
    );
    expect(
      canEditInspection(operator, {...inspection, 'status': 'en_proceso'}),
      isTrue,
    );
    for (final status in ['finalizada', 'cancelada']) {
      expect(
        canEditInspection(operator, {...inspection, 'status': status}),
        isFalse,
      );
    }
  });

  test(
    'provider envía solo cambios y permite borrar valores opcionales',
    () async {
      final requests = <http.Request>[];
      final api = ApiClient(
        client: MockClient((request) async {
          requests.add(request);
          return jsonResponse({'data': inspection}, 200);
        }),
      );
      final state = InspectionFormState(api, inspection: inspection);
      addTearDown(state.dispose);
      addTearDown(api.close);

      final payload = state.payload(
        {
          InspectionField.title: ' Señal dañada ',
          InspectionField.latitude: '21,0',
          InspectionField.building: '',
        },
        1,
        'alta',
      );
      expect(payload, {'building': null, 'priority': 'alta'});
      expect(await state.save({}), isNull);
      expect(requests, isEmpty);
      expect(await state.save(payload), inspection);
      expect(requests.single.method, 'PATCH');
      expect(requests.single.url.path, '/api/inspections/42');
      expect(jsonDecode(requests.single.body), payload);
    },
  );

  testWidgets('creación conserva el borrador y muestra errores del servidor', (
    tester,
  ) async {
    var attempts = 0;
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return jsonResponse({
            'data': [
              {'id': 1, 'name': 'Evacuación'},
            ],
          }, 200);
        }
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'title': 'Señal dañada',
          'description': 'La señal está caída.',
          'categoryId': 1,
          'priority': 'media',
        });
        attempts++;
        if (attempts == 1) throw http.ClientException('Sin conexión');
        return jsonResponse({
          'error': {
            'message': 'Revisa los datos enviados.',
            'details': [
              {'path': 'title', 'message': 'Revisa el título.'},
            ],
          },
        }, 422);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(
        home: InspectionFormPage(api: api, handleApiError: (_) async => false),
      ),
    );
    await tester.pumpAndSettle();

    final save = find.text('Guardar inspección');
    Future<void> submit() async {
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
    }

    await submit();
    expect(attempts, 0);
    expect(find.text('Campo obligatorio.'), findsNWidgets(2));
    expect(find.text('Selecciona una categoría activa.'), findsOneWidget);

    final title = find.byType(TextFormField).at(0);
    final description = find.byType(TextFormField).at(1);
    await tester.enterText(title, 'Señal dañada');
    await tester.enterText(description, 'La señal está caída.');
    final category = find.byType(DropdownButtonFormField<int>);
    await tester.ensureVisible(category);
    await tester.tap(category);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evacuación').last);
    await tester.pumpAndSettle();

    await submit();
    expect(find.textContaining('Comprueba tu conexión'), findsOneWidget);
    expect(find.text('Señal dañada'), findsOneWidget);
    await submit();
    expect(find.text('Revisa el título.'), findsOneWidget);
    expect(find.text('La señal está caída.'), findsOneWidget);
    expect(attempts, 2);
  });
}
