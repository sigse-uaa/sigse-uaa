import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sigse/app.dart';
import 'package:sigse/core/models/user.dart';
import 'package:sigse/features/inspections/state/inspection_status_actions.dart';

import '../../support/fakes.dart';

Map<String, dynamic> inspection(String status, {int ownerId = 3}) => {
  'id': 12,
  'title': 'Señal obstruida',
  'folio': 'SIG-2026-00012',
  'status': status,
  'priority': 'alta',
  'category': {'id': 1, 'name': 'Evacuación'},
  'createdBy': {'id': ownerId, 'name': 'Usuario Demo'},
  'createdAt': '2026-11-18T18:30:00Z',
};

/// API falsa con estado: aplica los cambios de estado como el backend (A1).
class FakeBackend {
  FakeBackend(String status) : current = inspection(status);

  Map<String, dynamic> current;
  final patches = <Map<String, dynamic>>[];
  final history = <Map<String, dynamic>>[
    {'action': 'creacion', 'newStatus': 'pendiente'},
  ];

  /// Si se define, responde al PATCH en lugar de aplicar el cambio.
  http.Response Function()? patchResponse;

  /// Si se definen, el PATCH o el GET del detalle esperan a que se completen.
  Completer<void>? patchGate;
  Completer<void>? detailGate;

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path == '/api/inspections/stats/summary') {
      return jsonResponse(statsBody(total: 1));
    }
    if (path == '/api/categories') return jsonResponse({'data': []});
    if (path == '/api/inspections') {
      return jsonResponse({
        'data': [current],
        'pagination': {'totalPages': 1},
      });
    }
    if (path == '/api/users') {
      expect(request.url.queryParameters, {'role': 'operador'});
      return jsonResponse({
        'data': [
          {'id': 1, 'name': 'Operador Demo 1', 'role': 'operador'},
          {'id': 2, 'name': 'Operador Demo 2', 'role': 'operador'},
        ],
      });
    }
    if (path == '/api/inspections/12/status') {
      expect(request.method, 'PATCH');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      patches.add(body);
      await patchGate?.future;
      final override = patchResponse;
      if (override != null) return override();
      history.add({
        'action': 'cambio_estado',
        'previousStatus': current['status'],
        'newStatus': body['status'],
        'comment': body['comment'],
      });
      current = {
        ...current,
        'status': body['status'],
        if (body['assignedTo'] != null)
          'assignedTo': {'id': body['assignedTo'], 'name': 'Operador Demo 2'},
        if (body['reviewResult'] != null) 'reviewResult': body['reviewResult'],
        if (body['finalCondition'] != null)
          'finalCondition': body['finalCondition'],
      };
      return jsonResponse({'data': current});
    }
    if (path == '/api/inspections/12') {
      await detailGate?.future;
      return jsonResponse({
        'data': {...current, 'evidences': [], 'history': history},
      });
    }
    return errorResponse(404, 'NOT_FOUND', 'Ruta inexistente');
  }
}

Future<FakeBackend> openApp(
  WidgetTester tester,
  String status, {
  User user = demoOperator,
  bool viaPanel = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(900, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final backend = FakeBackend(status);
  final api = fakeApi(backend.handle);
  addTearDown(api.close);
  final storage = await fakeStorage(savedSession(user: user));
  await tester.pumpWidget(SigseApp(storage: storage, apiClient: api));
  await tester.pumpAndSettle();
  await tester.tap(find.text(viaPanel ? 'Panel' : 'Inspecciones'));
  await tester.pumpAndSettle();
  return backend;
}

Future<void> openDetail(WidgetTester tester) async {
  await tester.tap(find.text('Señal obstruida'));
  await tester.pumpAndSettle();
}

/// Incluye las subclases (`FilledButton.icon`, `OutlinedButton.icon`…).
Finder _buttonWith(Finder text) => find.ancestor(
  of: text,
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

Finder button(String label) => _buttonWith(find.text(label));

Finder dialogButton(String label) => _buttonWith(
  find.descendant(of: find.byType(AlertDialog), matching: find.text(label)),
);

bool enabled(WidgetTester tester, Finder finder) =>
    tester.widget<ButtonStyleButton>(finder).onPressed != null;

Finder inCard(String text) =>
    find.descendant(of: find.byType(Card), matching: find.textContaining(text));

Finder badge(String label) =>
    find.descendant(of: find.byType(Chip), matching: find.text(label));

void main() {
  group('acciones según estado y rol', () {
    const operatorActions = {
      'pendiente': [InspectionAction.assign, InspectionAction.cancel],
      'asignada': [InspectionAction.start, InspectionAction.cancel],
      'en_proceso': [InspectionAction.finish, InspectionAction.cancel],
      'finalizada': <InspectionAction>[],
      'cancelada': <InspectionAction>[],
    };
    for (final MapEntry(key: status, value: expected)
        in operatorActions.entries) {
      test('operador en $status', () {
        expect(inspectionActions(demoOperator, inspection(status)), expected);
      });
    }

    test('el usuario general solo cancela sus pendientes', () {
      expect(inspectionActions(demoUser, inspection('pendiente')), [
        InspectionAction.cancel,
      ]);
      expect(
        inspectionActions(demoUser, inspection('pendiente', ownerId: 99)),
        isEmpty,
      );
      for (final status in ['asignada', 'en_proceso', 'finalizada']) {
        expect(inspectionActions(demoUser, inspection(status)), isEmpty);
      }
    });

    test('el resultado cuenta caracteres sin espacios de los extremos', () {
      expect(isValidReviewResult('   123456789   '), isFalse);
      expect(isValidReviewResult('  1234567890 '), isTrue);
    });
  });

  testWidgets('el operador completa el flujo desde el panel', (tester) async {
    final backend = await openApp(tester, 'pendiente', viaPanel: true);
    expect(find.text('Panel del operador'), findsOneWidget);
    await openDetail(tester);

    expect(badge('Pendiente'), findsOneWidget);
    expect(button('Asignar'), findsOneWidget);
    expect(button('Cancelar'), findsOneWidget);
    expect(button('Iniciar'), findsNothing);
    expect(button('Finalizar'), findsNothing);

    await tester.tap(button('Asignar'));
    await tester.pumpAndSettle();
    expect(enabled(tester, dialogButton('Asignar')), isFalse);
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Operador Demo 2').last);
    await tester.pumpAndSettle();
    await tester.tap(dialogButton('Asignar'));
    await tester.pumpAndSettle();
    expect(backend.patches.last, {'status': 'asignada', 'assignedTo': 2});
    expect(badge('Asignada'), findsOneWidget);
    expect(find.text('Operador asignado: Operador Demo 2'), findsOneWidget);
    expect(find.text('Pendiente → Asignada\nAutor sin registrar'), findsOne);
    expect(button('Asignar'), findsNothing);

    await tester.tap(button('Iniciar'));
    await tester.pumpAndSettle();
    expect(backend.patches.last, {'status': 'en_proceso'});
    expect(badge('En proceso'), findsOneWidget);

    await tester.tap(button('Finalizar'));
    await tester.pumpAndSettle();
    expect(find.text(finalizationRule), findsOneWidget);
    expect(enabled(tester, dialogButton('Finalizar')), isFalse);
    await tester.enterText(find.byType(TextField), '  corto   ');
    await tester.pumpAndSettle();
    expect(enabled(tester, dialogButton('Finalizar')), isFalse);
    await tester.enterText(find.byType(TextField), ' Se cambió la señal ');
    await tester.pumpAndSettle();
    expect(
      enabled(tester, dialogButton('Finalizar')),
      isFalse,
      reason: 'falta la condición final',
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reemplazada').last);
    await tester.pumpAndSettle();
    await tester.tap(dialogButton('Finalizar'));
    await tester.pumpAndSettle();
    expect(backend.patches.last, {
      'status': 'finalizada',
      'reviewResult': 'Se cambió la señal',
      'finalCondition': 'reemplazada',
    });
    expect(badge('Finalizada'), findsOneWidget);
    expect(find.text('Acciones'), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(inCard('SIG-2026-00012 · Finalizada'), findsOneWidget);
  });

  testWidgets('si otro operador cambió el estado, avisa y recarga', (
    tester,
  ) async {
    final backend = await openApp(tester, 'pendiente');
    await openDetail(tester);
    backend.patchResponse = () {
      backend.current = {...backend.current, 'status': 'cancelada'};
      return errorResponse(
        422,
        'INVALID_TRANSITION',
        'El cambio de estado no está permitido.',
      );
    };

    await tester.tap(button('Cancelar'));
    await tester.pumpAndSettle();
    await tester.tap(dialogButton('Cancelar inspección'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Otro usuario cambió el estado'), findsOne);
    expect(badge('Cancelada'), findsOneWidget);
    expect(find.text('Acciones'), findsNothing);
  });

  testWidgets('muestra el 422 de la regla si la API rechaza finalizar', (
    tester,
  ) async {
    final backend = await openApp(tester, 'en_proceso');
    await openDetail(tester);
    const message =
        'Indica el resultado de la revisión (mínimo 10 caracteres) y la '
        'condición final.';
    backend.patchResponse = () =>
        errorResponse(422, 'FINALIZATION_REQUIRED_FIELDS', message);

    await tester.tap(button('Finalizar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Revisión completa');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buena').last);
    await tester.pumpAndSettle();
    await tester.tap(dialogButton('Finalizar'));
    await tester.pumpAndSettle();

    expect(find.text(message), findsOneWidget);
    expect(badge('En proceso'), findsOneWidget);
    expect(button('Finalizar'), findsOneWidget);
  });

  testWidgets('el usuario general no ve el panel y solo cancela', (
    tester,
  ) async {
    final backend = await openApp(tester, 'pendiente', user: demoUser);
    expect(find.text('Panel'), findsNothing);
    await openDetail(tester);
    expect(button('Cancelar'), findsOneWidget);
    expect(button('Asignar'), findsNothing);

    await tester.tap(button('Cancelar'));
    await tester.pumpAndSettle();
    await tester.tap(dialogButton('Volver'));
    await tester.pumpAndSettle();
    expect(backend.patches, isEmpty);

    await tester.tap(button('Cancelar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Ya se arregló ');
    await tester.tap(dialogButton('Cancelar inspección'));
    await tester.pumpAndSettle();
    expect(backend.patches, [
      {'status': 'cancelada', 'comment': 'Ya se arregló'},
    ]);
    expect(badge('Cancelada'), findsOneWidget);
  });

  testWidgets('deslizar una tarjeta del panel la cancela con confirmación', (
    tester,
  ) async {
    final backend = await openApp(tester, 'asignada', viaPanel: true);

    await tester.drag(find.text('Señal obstruida'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(dialogButton('Volver'));
    await tester.pumpAndSettle();
    expect(backend.patches, isEmpty);
    expect(find.text('Señal obstruida'), findsOneWidget);

    await tester.drag(find.text('Señal obstruida'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(dialogButton('Cancelar inspección'));
    await tester.pumpAndSettle();
    expect(backend.patches, [
      {'status': 'cancelada'},
    ]);
    expect(inCard('SIG-2026-00012 · Cancelada'), findsOneWidget);

    // Ya cancelada: la tarjeta deja de poder deslizarse.
    await tester.drag(find.text('Señal obstruida'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('salir del detalle mientras se guarda recarga el panel', (
    tester,
  ) async {
    final backend = await openApp(tester, 'asignada', viaPanel: true);
    await openDetail(tester);
    final gate = backend.patchGate = Completer<void>();

    await tester.tap(button('Iniciar'));
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(inCard('SIG-2026-00012 · Asignada'), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(backend.patches, [
      {'status': 'en_proceso'},
    ]);
    expect(inCard('SIG-2026-00012 · En proceso'), findsOneWidget);
  });

  testWidgets('las acciones siguen deshabilitadas mientras se recarga', (
    tester,
  ) async {
    final backend = await openApp(tester, 'asignada');
    await openDetail(tester);
    final gate = backend.detailGate = Completer<void>();

    await tester.tap(button('Iniciar'));
    await tester.pump();
    await tester.pump();
    expect(backend.patches, [
      {'status': 'en_proceso'},
    ]);
    expect(badge('Asignada'), findsOneWidget, reason: 'la recarga sigue');
    expect(enabled(tester, button('Iniciar')), isFalse);
    expect(enabled(tester, button('Cancelar')), isFalse);

    gate.complete();
    await tester.pumpAndSettle();
    expect(badge('En proceso'), findsOneWidget);
    expect(enabled(tester, button('Finalizar')), isTrue);
  });
}
