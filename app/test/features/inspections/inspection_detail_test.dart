import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sigse/app.dart';

import '../../support/fakes.dart';

const inspection = {
  'id': 12,
  'title': 'Señal obstruida',
  'folio': 'SIG-2026-00012',
  'status': 'pendiente',
  'priority': 'alta',
  'category': {'id': 1, 'name': 'Evacuación'},
  'createdBy': {'id': 3, 'name': 'Usuario Demo'},
  'createdAt': '2026-11-18T18:30:00Z',
};

Future<void> openDetail(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) detailResponse,
) async {
  final api = fakeApi((request) async {
    expect(request.headers['authorization'], 'Bearer jwt');
    return switch (request.url.path) {
      '/api/inspections/stats/summary' => jsonResponse(statsBody(total: 1)),
      '/api/categories' => jsonResponse({
        'data': [inspection['category']],
      }),
      '/api/inspections' => jsonResponse({
        'data': [inspection],
        'pagination': {'totalPages': 1},
      }),
      _ => detailResponse(request),
    };
  });
  addTearDown(api.close);
  final storage = await fakeStorage(savedSession());
  await tester.pumpWidget(SigseApp(storage: storage, apiClient: api));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Inspecciones'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Señal obstruida'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('abre el detalle, muestra el historial y carga fotos con token', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final downloads = <String>[];
    await openDetail(tester, (request) async {
      final path = request.url.path;
      if (path == '/api/inspections/12') {
        return jsonResponse({
          'data': {
            ...inspection,
            'description': 'La puerta tapa la señal.',
            'latitude': 21.9131,
            'longitude': -102.3157,
            'evidences': [
              for (final (id, name) in [(1, 'real.gif'), (2, 'faltante.jpg')])
                {
                  'id': id,
                  'type': 'foto',
                  'mimeType': id == 1 ? 'image/gif' : 'image/jpeg',
                  'filePath': '/uploads/$name',
                  'originalName': name,
                },
            ],
            'history': [
              {'action': 'creacion', 'newStatus': 'pendiente'},
              {'action': 'evidencia', 'comment': 'Foto agregada'},
            ],
          },
        });
      }
      downloads.add(path);
      if (path == '/uploads/real.gif') {
        return http.Response.bytes(
          base64Decode(
            'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7',
          ),
          200,
        );
      }
      return errorResponse(404, 'NOT_FOUND', 'Archivo inexistente');
    });

    expect(find.text('Descripción: La puerta tapa la señal.'), findsOneWidget);
    expect(find.text('Latitud: 21.9131'), findsOneWidget);
    expect(find.text('Longitud: -102.3157'), findsOneWidget);
    expect(find.text('Foto no disponible'), findsOneWidget);
    expect(
      downloads,
      unorderedEquals(['/uploads/real.gif', '/uploads/faltante.jpg']),
    );
    expect(
      tester.getTopLeft(find.text('creacion')).dy,
      lessThan(tester.getTopLeft(find.text('evidencia')).dy),
    );
    expect(find.text('Foto agregada\nAutor sin registrar'), findsOneWidget);

    final image = tester.widget<Image>(find.byType(Image));
    await tester.runAsync(() async {
      final decoded = Completer<void>();
      final stream = image.image.resolve(ImageConfiguration.empty);
      final listener = ImageStreamListener((info, _) {
        info.dispose();
        decoded.complete();
      }, onError: (error, stack) => decoded.completeError(error, stack));
      stream.addListener(listener);
      try {
        await decoded.future.timeout(const Duration(seconds: 5));
      } finally {
        stream.removeListener(listener);
      }
    });
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Image));
    await tester.pumpAndSettle();
    final viewer = find.byType(InteractiveViewer);
    expect(viewer, findsOneWidget);

    final transform = find.descendant(
      of: viewer,
      matching: find.byType(Transform),
    );
    final center = tester.getCenter(viewer);
    final leftFinger = await tester.startGesture(center - const Offset(50, 0));
    final rightFinger = await tester.startGesture(center + const Offset(50, 0));
    await leftFinger.moveBy(const Offset(-60, 0));
    await rightFinger.moveBy(const Offset(60, 0));
    await leftFinger.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(
      tester.widget<Transform>(transform.first).transform.getMaxScaleOnAxis(),
      greaterThan(1),
    );
    await leftFinger.up();
    await rightFinger.up();
    await tester.pumpAndSettle();
  });

  for (final (status, code, message) in [
    (403, 'FORBIDDEN', 'No tienes permiso para ver esta inspección.'),
    (404, 'NOT_FOUND', 'La inspección no existe.'),
  ]) {
    testWidgets('muestra el error $status y regresa al listado', (
      tester,
    ) async {
      await openDetail(tester, (request) async {
        expect(request.url.path, '/api/inspections/12');
        return errorResponse(status, code, message);
      });
      expect(find.text(message), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Señal obstruida'), findsOneWidget);
      expect(find.text(message), findsNothing);
    });
  }
}
