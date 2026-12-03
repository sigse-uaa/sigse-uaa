import 'dart:async';

import 'package:flutter/material.dart';

import '../data/inspection_device_resources.dart';

class InspectionMeasurements extends StatefulWidget {
  const InspectionMeasurements({
    super.key,
    required this.resources,
    required this.enabled,
    required this.onLocation,
    required this.onTilt,
  });

  final InspectionDeviceResources resources;
  final bool enabled;
  final ValueChanged<InspectionLocation> onLocation;
  final ValueChanged<double> onTilt;

  @override
  State<InspectionMeasurements> createState() => _InspectionMeasurementsState();
}

class _InspectionMeasurementsState extends State<InspectionMeasurements> {
  bool _locating = false;
  InspectionLocation? _location;
  DeviceResourceException? _error;

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final location = await widget.resources.locate();
      if (!mounted || !widget.enabled) return;
      setState(() => _location = location);
      widget.onLocation(location);
    } on DeviceResourceException catch (failure) {
      if (mounted) setState(() => _error = failure);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = const DeviceResourceException(
            'No se pudo obtener la ubicación. Reintenta o ingresa las coordenadas.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _measureTilt() async {
    final angle = await showDialog<double>(
      context: context,
      builder: (_) => _TiltDialog(resources: widget.resources),
    );
    if (mounted && widget.enabled && angle != null) widget.onTilt(angle);
  }

  @override
  Widget build(BuildContext context) {
    final location = _location;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.resources.supportsLocation)
          OutlinedButton.icon(
            onPressed: widget.enabled && !_locating ? _locate : null,
            icon: const Icon(Icons.my_location),
            label: Text(
              _locating ? 'Obteniendo ubicación…' : 'Usar mi ubicación',
            ),
          ),
        if (location != null)
          Text(
            'Última medición: ${location.latitude.toStringAsFixed(6)}, '
            '${location.longitude.toStringAsFixed(6)} · precisión ${location.accuracy.toStringAsFixed(1)} m',
          ),
        if (_error case final error?)
          ResourceErrorView(resources: widget.resources, error: error),
        if (widget.resources.isAndroid)
          OutlinedButton.icon(
            onPressed: widget.enabled ? _measureTilt : null,
            icon: const Icon(Icons.screen_rotation_outlined),
            label: const Text('Medir inclinación'),
          ),
      ],
    );
  }
}

class ResourceErrorView extends StatefulWidget {
  const ResourceErrorView({
    super.key,
    required this.resources,
    required this.error,
  });

  final InspectionDeviceResources resources;
  final DeviceResourceException error;

  @override
  State<ResourceErrorView> createState() => _ResourceErrorViewState();
}

class _ResourceErrorViewState extends State<ResourceErrorView> {
  bool _settingsUnavailable = false;

  Future<void> _open(ResourceSettings settings) async {
    var opened = false;
    try {
      opened = await widget.resources.openSettings(settings);
    } catch (_) {
      // Some devices do not expose a settings activity.
    }
    if (mounted) setState(() => _settingsUnavailable = !opened);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.error.message),
        if (widget.error.settings case final settings?)
          TextButton(
            onPressed: () => _open(settings),
            child: const Text('Abrir ajustes'),
          ),
        if (_settingsUnavailable)
          const Text('Abre los ajustes del dispositivo y vuelve a intentar.'),
      ],
    );
  }
}

class _TiltDialog extends StatefulWidget {
  const _TiltDialog({required this.resources});

  final InspectionDeviceResources resources;

  @override
  State<_TiltDialog> createState() => _TiltDialogState();
}

class _TiltDialogState extends State<_TiltDialog> {
  StreamSubscription<double>? _subscription;
  Timer? _timeout;
  double? _angle;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    _timeout = Timer(const Duration(seconds: 4), _unavailableSensor);
    try {
      _subscription = widget.resources.tilt().listen(
        (angle) {
          _timeout?.cancel();
          if (mounted) setState(() => _angle = angle);
        },
        onError: (Object _) => _unavailableSensor(),
        onDone: _unavailableSensor,
      );
    } catch (_) {
      _unavailableSensor();
    }
  }

  void _unavailableSensor() {
    _timeout?.cancel();
    unawaited(_subscription?.cancel());
    if (mounted) setState(() => _unavailable = true);
  }

  @override
  void dispose() {
    _timeout?.cancel();
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final angle = _angle;
    return AlertDialog(
      title: const Text('Inclinación de la señal'),
      content: Text(
        _unavailable
            ? 'El acelerómetro no está disponible. Ingresa la inclinación manualmente.'
            : 'Apoya el dorso del teléfono sobre la señal. Mantén el borde superior '
                  'hacia arriba y el teléfono quieto. Una señal vertical marca 0°.\n\n'
                  '${angle == null ? 'Esperando medición…' : '${angle.toStringAsFixed(1)}°'}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
        FilledButton(
          onPressed: angle != null && !_unavailable
              ? () => Navigator.pop(context, angle)
              : null,
          child: const Text('Capturar'),
        ),
      ],
    );
  }
}
