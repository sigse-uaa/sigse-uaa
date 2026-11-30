import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/inspection_device_resources.dart';
import '../data/inspection_photo.dart';
import 'inspection_measurements.dart';

class InspectionPhotoInput extends StatefulWidget {
  const InspectionPhotoInput({
    super.key,
    required this.resources,
    required this.description,
    required this.enabled,
    required this.onPhoto,
    required this.onPicking,
  });

  final InspectionDeviceResources resources;
  final TextEditingController description;
  final bool enabled;
  final ValueChanged<InspectionPhoto?> onPhoto;
  final ValueChanged<bool> onPicking;

  @override
  State<InspectionPhotoInput> createState() => _InspectionPhotoInputState();
}

class _InspectionPhotoInputState extends State<InspectionPhotoInput> {
  InspectionPhoto? _photo;
  Future<Uint8List?>? _preview;
  DeviceResourceException? _error;
  bool _picking = false;

  Future<Uint8List?> _loadPreview(InspectionPhoto photo) async {
    try {
      return await photo.preview().timeout(const Duration(seconds: 20));
    } catch (_) {
      return null;
    }
  }

  Future<void> _pick({required bool camera}) async {
    setState(() {
      _error = null;
      _picking = true;
    });
    widget.onPicking(true);
    try {
      final file = await widget.resources.pickPhoto(camera: camera);
      if (file == null) return;
      final photo = await InspectionPhoto.read(file);
      if (!mounted) return;
      setState(() {
        _photo = photo;
        _preview = _loadPreview(photo);
      });
      widget.onPhoto(photo);
    } on DeviceResourceException catch (error) {
      if (mounted) setState(() => _error = error);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = const DeviceResourceException(
            'No se pudo abrir la foto. Vuelve a intentar.',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _picking = false);
        widget.onPicking(false);
      }
    }
  }

  void _remove() {
    setState(() {
      _photo = null;
      _preview = null;
      _error = null;
    });
    widget.description.clear();
    widget.onPhoto(null);
  }

  Widget _image(Uint8List bytes, {int? cacheWidth}) => Image.memory(
    bytes,
    cacheWidth: cacheWidth,
    fit: BoxFit.contain,
    errorBuilder: (_, _, _) =>
        const Text('No se pudo mostrar la vista previa.'),
  );

  void _enlarge(Uint8List preview) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .65,
                ),
                child: _image(preview),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cerrar foto'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && !_picking;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Foto de evidencia',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Wrap(
          spacing: 8,
          children: [
            if (widget.resources.isAndroid)
              OutlinedButton.icon(
                onPressed: enabled ? () => _pick(camera: true) : null,
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Tomar foto'),
              ),
            OutlinedButton.icon(
              onPressed: enabled ? () => _pick(camera: false) : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Elegir imagen'),
            ),
          ],
        ),
        if (_picking) const LinearProgressIndicator(),
        if (_error case final failure?)
          ResourceErrorView(resources: widget.resources, error: failure),
        if (_photo case final photo?) ...[
          Text(photo.name),
          FutureBuilder<Uint8List?>(
            key: ObjectKey(photo),
            future: _preview,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              final preview = snapshot.data;
              if (preview == null) {
                return const Text(
                  'No se pudo mostrar la vista previa. Puedes cambiar o adjuntar la foto original.',
                );
              }
              return Semantics(
                button: true,
                label: 'Ampliar foto de evidencia',
                child: GestureDetector(
                  onLongPress: enabled ? () => _enlarge(preview) : null,
                  child: SizedBox(
                    width: 160,
                    height: 110,
                    child: _image(preview, cacheWidth: 320),
                  ),
                ),
              );
            },
          ),
          TextButton(
            onPressed: enabled ? _remove : null,
            child: const Text('Quitar foto seleccionada'),
          ),
          TextFormField(
            enabled: enabled,
            controller: widget.description,
            decoration: const InputDecoration(
              labelText: 'Descripción de la foto',
            ),
            maxLength: 255,
            validator: (value) => (value?.trim().length ?? 0) > 255
                ? 'Máximo 255 caracteres.'
                : null,
          ),
        ],
      ],
    );
  }
}
