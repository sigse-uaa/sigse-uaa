import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';

enum ResourceSettings { app, location }

class DeviceResourceException implements Exception {
  const DeviceResourceException(this.message, {this.settings});

  final String message;
  final ResourceSettings? settings;
}

typedef InspectionLocation = ({
  double latitude,
  double longitude,
  double accuracy,
});

class InspectionDeviceResources {
  bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get supportsGallery => kIsWeb || isAndroid;
  bool get supportsLocation => kIsWeb || isAndroid;

  Future<XFile?> pickPhoto({required bool camera}) async {
    if (camera) {
      final permission = await Permission.camera.request();
      if (!permission.isGranted) {
        throw DeviceResourceException(
          'Permite el acceso a la cámara para tomar una foto de la señal.',
          settings: permission.isPermanentlyDenied || permission.isRestricted
              ? ResourceSettings.app
              : null,
        );
      }
    }
    return ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      requestFullMetadata: false,
    );
  }

  Future<InspectionLocation> locate() async {
    if (!kIsWeb && !await Geolocator.isLocationServiceEnabled()) {
      throw const DeviceResourceException(
        'Activa la ubicación del dispositivo para obtener las coordenadas.',
        settings: ResourceSettings.location,
      );
    }

    const explanation =
        'Permite el acceso a la ubicación para registrar dónde está la señal.';
    if (!kIsWeb) {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw const DeviceResourceException(
          explanation,
          settings: ResourceSettings.app,
        );
      }
      if (permission == LocationPermission.denied) {
        throw const DeviceResourceException(explanation);
      }
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      ).timeout(const Duration(seconds: 25));
      return (
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
      );
    } on PermissionDeniedException {
      throw DeviceResourceException(
        kIsWeb
            ? '$explanation Revisa los permisos del sitio en el navegador.'
            : explanation,
      );
    } on LocationServiceDisabledException {
      throw DeviceResourceException(
        'Activa la ubicación del dispositivo y vuelve a intentar.',
        settings: kIsWeb ? null : ResourceSettings.location,
      );
    }
  }

  Future<bool> openSettings(ResourceSettings settings) => switch (settings) {
    ResourceSettings.app => openAppSettings(),
    ResourceSettings.location => Geolocator.openLocationSettings(),
  };

  Stream<double> tilt() =>
      accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval)
          .where((event) {
            final magnitude =
                event.x * event.x + event.y * event.y + event.z * event.z;
            return magnitude.isFinite && magnitude > 0;
          })
          .map((event) => tiltFromGravity(event.x, event.y, event.z));
}

double tiltFromGravity(double x, double y, double z) =>
    math.atan2(z, math.sqrt(x * x + y * y)) * 180 / math.pi;
