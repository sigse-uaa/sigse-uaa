import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sigse/app.dart';
import 'package:sigse/core/storage/storage_keys.dart';
import 'package:sigse/features/auth/presentation/login_page.dart';
import 'package:sigse/features/inspections/presentation/inspection_form_page.dart';

import '../../support/fakes.dart';

void main() {
  const failures = {
    'listado': (401, 'INVALID_TOKEN'),
    'categorías': (403, 'USER_INACTIVE'),
    'guardado': (401, 'INVALID_TOKEN'),
  };
  for (final entry in failures.entries) {
    testWidgets('E3 cierra la sesión ante un fallo de ${entry.key}', (
      tester,
    ) async {
      final storage = await fakeStorage(savedSession());
      final (status, code) = entry.value;
      var categoryRequests = 0;
      final api = fakeApi((request) async {
        expect(request.headers['authorization'], 'Bearer jwt');
        final path = request.url.path;
        if (path.endsWith('/stats/summary')) return jsonResponse(statsBody());
        if (path.endsWith('/categories') &&
            (++categoryRequests == 1 || entry.key != 'categorías')) {
          return jsonResponse({
            'data': [
              {'id': 1, 'name': 'Evacuación'},
            ],
          });
        }
        if (path.endsWith('/inspections') &&
            request.method == 'GET' &&
            entry.key != 'listado') {
          return jsonResponse({
            'data': [],
            'pagination': {'totalPages': 0},
          });
        }
        return errorResponse(status, code, 'La sesión ya no está activa.');
      });
      addTearDown(api.close);
      await tester.pumpWidget(SigseApp(storage: storage, apiClient: api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inspecciones'));
      await tester.pumpAndSettle();

      if (entry.key != 'listado') {
        await tester.tap(find.text('Nueva inspección'));
        await tester.pumpAndSettle();
      }
      if (entry.key == 'guardado') {
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'Señal dañada',
        );
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'Descripción del daño.',
        );
        final dropdown = find.byType(DropdownButtonFormField<int>);
        await tester.ensureVisible(dropdown);
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Evacuación').last);
        await tester.pumpAndSettle();
        final save = find.text('Guardar inspección');
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
      }

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(InspectionFormPage), findsNothing);
      expect(api.token, isNull);
      expect(storage.readString(StorageKeys.token), isNull);
    });
  }
}
