import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sigse/app.dart';
import 'package:sigse/core/storage/storage_keys.dart';
import 'package:sigse/features/auth/presentation/login_page.dart';

import '../../support/fakes.dart';

void main() {
  testWidgets('carga el perfil, valida y actualiza el nombre de la sesión', (
    tester,
  ) async {
    final storage = await fakeStorage(savedSession());
    var patches = 0;
    final api = fakeApi((request) async {
      expect(request.headers['authorization'], 'Bearer jwt');
      if (request.url.path.endsWith('/stats/summary')) {
        return jsonResponse(statsBody());
      }
      if (request.method == 'PATCH') {
        expect(request.url.path, '/api/users/me');
        final update = jsonDecode(request.body);
        if (++patches == 1) {
          expect(update, {'name': 'Nombre rechazado'});
          return errorResponse(
            422,
            'VALIDATION_ERROR',
            'Revisa los datos.',
            details: [
              {'path': 'name', 'message': 'Revisa el nombre.'},
            ],
          );
        }
        expect(update, {'name': 'Nombre actualizado'});
        return jsonResponse({
          'user': {...demoUser.toJson(), 'name': 'Nombre actualizado'},
        });
      }
      return jsonResponse({'user': demoUser.toJson()});
    });
    addTearDown(api.close);
    await tester.pumpWidget(SigseApp(storage: storage, apiClient: api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('Correo: ${demoUser.email}'), findsOneWidget);
    expect(find.text('Rol: Usuario'), findsOneWidget);

    final name = find.byType(TextFormField);
    final save = find.text('Guardar nombre');
    await tester.enterText(name, 'Ab');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('El nombre debe tener al menos 3 caracteres'),
      findsOneWidget,
    );
    expect(patches, 0);

    await tester.enterText(name, 'Nombre rechazado');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Revisa el nombre.'), findsOneWidget);

    await tester.enterText(name, '  Nombre actualizado  ');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(storage.readMap(StorageKeys.user)?['name'], 'Nombre actualizado');
    expect(storage.readString(StorageKeys.token), 'jwt');
    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();
    expect(find.text('Hola, Nombre actualizado'), findsOneWidget);
  });

  testWidgets('aplica el tema y lo conserva tras cerrar sesión y reabrir', (
    tester,
  ) async {
    final storage = await fakeStorage({
      ...savedSession(),
      StorageKeys.inspectionsCache(demoUser.id): '[]',
    });
    final api = fakeApi((request) async {
      if (request.url.path.endsWith('/stats/summary')) {
        return jsonResponse(statsBody());
      }
      return jsonResponse({'user': demoUser.toJson()});
    });
    addTearDown(api.close);
    await tester.pumpWidget(SigseApp(storage: storage, apiClient: api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sistema'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oscuro').last);
    await tester.pumpAndSettle();
    expect(storage.readString(StorageKeys.themeMode), 'dark');
    expect(
      Theme.of(tester.element(find.text('Mi perfil'))).brightness,
      Brightness.dark,
    );

    await tester.ensureVisible(find.text('Cerrar sesión'));
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(storage.readString(StorageKeys.token), isNull);
    expect(storage.readMap(StorageKeys.user), isNull);
    expect(
      storage.readString(StorageKeys.inspectionsCache(demoUser.id)),
      isNull,
    );

    await tester.pumpWidget(const SizedBox());
    final reopened = await reopenStorage();
    await tester.pumpWidget(SigseApp(storage: reopened, apiClient: api));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(LoginPage))).brightness,
      Brightness.dark,
    );
  });
}
