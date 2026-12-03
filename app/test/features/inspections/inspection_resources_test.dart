import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sigse/features/inspections/data/inspection_device_resources.dart';
import 'package:sigse/features/inspections/data/inspection_photo.dart';
import 'package:sigse/features/inspections/presentation/inspection_form_page.dart';
import 'package:sigse/features/inspections/presentation/inspection_measurements.dart';
import 'package:sigse/features/inspections/presentation/inspection_photo_input.dart';
import 'package:sigse/features/inspections/state/inspection_submission.dart';

import '../../support/fakes.dart';

final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jfZkAAAAASUVORK5CYII=',
);

class DeniedLocation extends InspectionDeviceResources {
  int attempts = 0;
  ResourceSettings? opened;

  @override
  bool get supportsLocation => true;
  @override
  bool get isAndroid => false;

  @override
  Future<InspectionLocation> locate() async {
    attempts++;
    if (attempts == 1) {
      throw const DeviceResourceException(
        'Permite la ubicación para registrar la señal.',
        settings: ResourceSettings.app,
      );
    }
    return (latitude: 21.88, longitude: -102.3, accuracy: 8.0);
  }

  @override
  Future<bool> openSettings(ResourceSettings settings) async {
    opened = settings;
    return true;
  }
}

class PhotoGallery extends InspectionDeviceResources {
  @override
  bool get supportsGallery => true;
  @override
  bool get supportsLocation => false;
  @override
  bool get isAndroid => false;

  @override
  Future<XFile> pickPhoto({required bool camera}) async => MemoryPhoto();
}

class MemoryPhoto extends XFile {
  MemoryPhoto() : super.fromData(png, name: 'senal.png', path: 'senal.png');

  @override
  Future<int> length() async => png.length;

  @override
  Future<Uint8List> readAsBytes() async => png;
}

class DeniedCamera extends PhotoGallery {
  int attempts = 0;

  @override
  bool get isAndroid => true;

  @override
  Future<XFile> pickPhoto({required bool camera}) async {
    expect(camera, isTrue);
    if (++attempts == 1) {
      throw const DeviceResourceException(
        'Permite el acceso a la cámara para tomar una foto de la señal.',
      );
    }
    return super.pickPhoto(camera: camera);
  }
}

void main() {
  test('valida contenido de la foto, tamaño y extensión de subida', () async {
    final photo = await InspectionPhoto.read(
      XFile.fromData(png, name: 'senal.bin', path: 'senal.bin'),
    );
    expect(photo.name, 'senal.png');
    expect(await photo.preview(), png);
    await expectLater(
      InspectionPhoto.read(
        XFile.fromData(
          Uint8List.fromList(utf8.encode('%PDF-1.7')),
          name: 'falsa.png',
          path: 'falsa.png',
        ),
      ),
      throwsA(isA<DeviceResourceException>()),
    );
    await expectLater(
      InspectionPhoto.read(
        XFile.fromData(
          Uint8List(InspectionPhoto.maxBytes + 1),
          name: 'grande.jpg',
          path: 'grande.jpg',
        ),
      ),
      throwsA(isA<DeviceResourceException>()),
    );
  });

  test('reintenta la evidencia sobre la inspección ya guardada', () async {
    var saves = 0;
    var uploads = 0;
    final api = fakeApi((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/inspections/42/evidences');
      expect(
        request.headers['content-type'],
        startsWith('multipart/form-data;'),
      );
      final multipart = latin1.decode(request.bodyBytes);
      expect(multipart, contains('name="file"; filename="senal.png"'));
      expect(multipart, contains('name="description"'));
      expect(multipart, contains('Foto de prueba'));
      uploads++;
      return uploads == 1
          ? errorResponse(413, 'FILE_TOO_LARGE', 'Archivo demasiado grande')
          : jsonResponse({
              'data': {'id': 7},
            }, 201);
    });
    addTearDown(api.close);
    final submission = InspectionSubmission(api, (_) async => false);
    final photo = await InspectionPhoto.read(
      XFile.fromData(png, name: 'senal.png', path: 'senal.png'),
    );

    Future<Map<String, dynamic>?> submit() => submission.submit(
      save: () async {
        saves++;
        return {'id': 42, 'folio': 'SIG-2026-00042'};
      },
      photo: photo,
      description: 'Foto de prueba',
    );

    expect(await submit(), isNull);
    expect(submission.saved?['id'], 42);
    expect(submission.uploadError, contains('8 MiB'));
    expect((await submit())?['id'], 42);
    expect(saves, 1);
    expect(uploads, 2);
  });

  test('la inclinación se mide respecto del plano vertical', () {
    expect(tiltFromGravity(0, 9.8, 0), closeTo(0, .01));
    expect(tiltFromGravity(0, 1, 1), closeTo(45, .01));
    expect(tiltFromGravity(0, 0, -9.8), closeTo(-90, .01));
  });

  testWidgets('permite volver a usar la cámara después de denegarla', (
    tester,
  ) async {
    final resources = DeniedCamera();
    final description = TextEditingController();
    addTearDown(description.dispose);
    InspectionPhoto? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InspectionPhotoInput(
            resources: resources,
            description: description,
            enabled: true,
            onPhoto: (photo) => selected = photo,
            onPicking: (_) {},
          ),
        ),
      ),
    );
    final takePhoto = find.text('Tomar foto');
    await tester.tap(takePhoto);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Permite el acceso a la cámara'),
      findsOneWidget,
    );
    expect(selected, isNull);
    await tester.tap(takePhoto);
    await tester.pumpAndSettle();
    expect(selected?.name, 'senal.png');
  });

  testWidgets('conserva la miniatura y la descripción si falla la subida', (
    tester,
  ) async {
    var creations = 0;
    var uploads = 0;
    final api = fakeApi((request) async {
      if (request.url.path.endsWith('/categories')) {
        return jsonResponse({
          'data': [
            {'id': 1, 'name': 'Evacuación'},
          ],
        });
      }
      if (request.url.path.endsWith('/evidences')) {
        uploads++;
        return errorResponse(415, 'UNSUPPORTED_FILE_TYPE', 'Formato inválido');
      }
      creations++;
      return jsonResponse({
        'data': {'id': 42, 'folio': 'SIG-2026-00042'},
      }, 201);
    });
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(
        home: InspectionFormPage(
          api: api,
          handleApiError: (_) async => false,
          resources: PhotoGallery(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Señal dañada');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Descripción del daño.',
    );
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evacuación').last);
    await tester.pumpAndSettle();

    Future<void> tap(String label) async {
      final button = find.text(label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tap('Elegir imagen');
    final description = find.byType(TextFormField).last;
    await tester.ensureVisible(description);
    await tester.enterText(description, 'Señal de prueba');
    await tap('Guardar inspección');
    expect(find.text('senal.png'), findsOneWidget);
    expect(find.text('Señal de prueba'), findsOneWidget);
    expect(
      find.textContaining('El servidor no acepta esta imagen'),
      findsOneWidget,
    );
    await tap('Reintentar subida');
    expect(creations, 1);
    expect(uploads, 2);
  });

  testWidgets(
    'ubicación denegada explica el permiso, abre ajustes y permite reintentar',
    (tester) async {
      final resources = DeniedLocation();
      InspectionLocation? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InspectionMeasurements(
              resources: resources,
              enabled: true,
              onLocation: (value) => captured = value,
              onTilt: (_) {},
            ),
          ),
        ),
      );
      final locate = find.text('Usar mi ubicación');
      await tester.tap(locate);
      await tester.pumpAndSettle();
      expect(find.textContaining('Permite la ubicación'), findsOneWidget);
      expect(captured, isNull);
      await tester.tap(find.text('Abrir ajustes'));
      await tester.pumpAndSettle();
      expect(resources.opened, ResourceSettings.app);
      await tester.tap(locate);
      await tester.pumpAndSettle();
      expect(captured?.latitude, 21.88);
      expect(find.textContaining('precisión 8.0 m'), findsOneWidget);
    },
  );
}
