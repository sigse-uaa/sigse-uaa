import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:sigse/app.dart';
import 'package:sigse/core/network/api_client.dart';
import 'package:sigse/features/inspections/data/inspection_photo.dart';
import 'package:sigse/features/inspections/state/inspection_submission.dart';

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

// Imagen HEIC de 32 × 32 píxeles, generada para esta prueba.
const heicFixture =
    'AAAAHGZ0eXBoZWljAAAAAG1pZjFoZWljbWlhZgAAAX1tZXRhAAAAAAAAACFoZGxy'
    'AAAAAAAAAABwaWN0AAAAAAAAAAAAAAAAAAAAACJpbG9jAAAAAERAAAEAAQAAAAAB'
    'oQABAAAAAAAAABwAAAAjaWluZgAAAAAAAQAAABVpbmZlAgAAAAABAABodmMxAAAA'
    'AA5waXRtAAAAAAABAAAA/WlwcnAAAADdaXBjbwAAAHZodmNDAQNwAAAAkAAAAAAA'
    'HvAA/P34+AAADwNgAAEAGEABDAH//wNwAAADAJAAAAMAAAMAHroCQGEAAQAqQgEB'
    'A3AAAAMAkAAAAwAAAwAeoCCBBZbq5Ka5uAhoMCAAAAMDIAAAAwAhYgABAAZEAcFzw'
    'IkAAAATY29scm5jbHgAAQANAAaAAAAAFGlzcGUAAAAAAAAAQAAAAEAAAAAoY2xhcAA'
    'AACAAAAABAAAAIAAAAAH////gAAAAAv///+AAAAACAAAAEHBpeGkAAAAAAwgICAAA'
    'ABhpcG1hAAAAAAAAAAEAAQWBAgMFhAAAACRtZGF0AAAAGCgBrxOA9SeBP//S5R/9'
    '+2r/wqHfnny1PA==';

Future<void> openDetail(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) detailResponse, {
  Future<void> Function(ApiClient)? beforeOpen,
}) async {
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
  if (beforeOpen != null) await beforeOpen(api);
  await tester.tap(find.text('Inspecciones'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Señal obstruida'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('abre el detalle y permite ampliar una foto HEIC de A3', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final original = base64Decode(heicFixture);
    final photo = await InspectionPhoto.read(
      XFile.fromData(original, name: 'real.heic', path: 'real.heic'),
    );
    Uint8List? uploadedPhoto;
    final downloads = <String>[];
    await openDetail(
      tester,
      beforeOpen: (api) async {
        final submission = InspectionSubmission(api, (_) async => false);
        final result = await submission.submit(
          save: () async => inspection,
          photo: photo,
          description: '',
        );
        expect(result, inspection);
        expect(uploadedPhoto, original);
      },
      (request) async {
        final path = request.url.path;
        if (path == '/api/inspections/12/evidences' &&
            request.method == 'POST') {
          final boundary = request.headers['content-type']!
              .split('boundary=')
              .last;
          final parts = MimeMultipartTransformer(boundary)
              .bind(Stream.value(request.bodyBytes));
          await for (final part in parts) {
            expect(part.headers['content-disposition'], contains('real.heic'));
            final bytes = await part.expand((chunk) => chunk).toList();
            uploadedPhoto = Uint8List.fromList(bytes);
          }
          return jsonResponse({
            'data': {'id': 1},
          }, 201);
        }
        if (path == '/api/inspections/12') {
          return jsonResponse({
            'data': {
              ...inspection,
              'description': 'La puerta tapa la señal.',
              'latitude': 21.9131,
              'longitude': -102.3157,
              'evidences': [
                for (final (id, name) in [(1, photo.name), (2, 'faltante.jpg')])
                  {
                    'id': id,
                    'type': 'foto',
                    'mimeType': id == 1 ? 'image/heic' : 'image/jpeg',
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
        if (path == '/uploads/${photo.name}') {
          return http.Response.bytes(uploadedPhoto!, 200);
        }
        return errorResponse(404, 'NOT_FOUND', 'Archivo inexistente');
      },
    );

    expect(find.text('Descripción: La puerta tapa la señal.'), findsOneWidget);
    expect(find.text('Latitud: 21.9131'), findsOneWidget);
    expect(find.text('Longitud: -102.3157'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('creacion')).dy,
      lessThan(tester.getTopLeft(find.text('evidencia')).dy),
    );
    expect(find.text('Foto agregada\nAutor sin registrar'), findsOneWidget);

    await tester.runAsync(() async {
      final thumbnail = find.byType(Image);
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (thumbnail.evaluate().isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await tester.pump();
      }
      expect(thumbnail, findsOneWidget);
      final image = tester.widget<Image>(thumbnail);
      expect((image.image as MemoryImage).bytes.take(4), [137, 80, 78, 71]);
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
    expect(find.text('Foto no disponible'), findsOneWidget);
    expect(
      downloads,
      unorderedEquals(['/uploads/real.heic', '/uploads/faltante.jpg']),
    );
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
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Señal obstruida'), findsOneWidget);
      expect(find.text(message), findsNothing);
    });
  }
}
