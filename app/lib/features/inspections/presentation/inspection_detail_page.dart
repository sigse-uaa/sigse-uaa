import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../data/inspection_photo.dart';
import '../state/inspection_form_state.dart';
import 'inspection_actions.dart';

class InspectionDetailPage extends StatefulWidget {
  const InspectionDetailPage({
    super.key,
    required this.api,
    required this.id,
    required this.title,
    required this.handleApiError,
    this.onChanged,
  });

  final ApiClient api;
  final int id;
  final String title;
  final Future<bool> Function(ApiException) handleApiError;

  /// Avisa que el estado pudo cambiar (para que el listado se recargue).
  final VoidCallback? onChanged;

  @override
  State<InspectionDetailPage> createState() => _InspectionDetailPageState();
}

class _InspectionDetailPageState extends State<InspectionDetailPage> {
  late Future<Map<String, dynamic>> _detail;

  @override
  void initState() {
    super.initState();
    _detail = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    try {
      final response = await widget.api.get('/inspections/${widget.id}');
      final data = response['data'];
      if (data is! Map<String, dynamic>) throw ApiException.invalidResponse();
      return data;
    } on ApiException catch (error) {
      await widget.handleApiError(error);
      rethrow;
    }
  }

  /// Recarga sin quitar lo que ya se ve: el `FutureBuilder` conserva los datos
  /// anteriores mientras espera, y así el badge anima el cambio de estado.
  /// Primero avisa al listado: la respuesta puede llegar cuando el detalle ya
  /// se cerró, y entonces solo queda recargar el listado.
  void _statusChanged() {
    widget.onChanged?.call();
    if (!mounted) return;
    setState(() {
      _detail = _load();
    });
  }

  Widget _error(Object? error) {
    final status = error is ApiException ? error.statusCode : null;
    final message = switch (status) {
      403 => 'No tienes permiso para ver esta inspección.',
      404 => 'La inspección no existe.',
      _ => 'No se pudo cargar la inspección.',
    };
    return ErrorView(
      message: message,
      onRetry: status == 403 || status == 404
          ? null
          : () => setState(() {
              _detail = _load();
            }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _detail,
      builder: (context, snapshot) {
        final detail = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: Hero(
              tag: 'inspection-${widget.id}',
              child: Material(
                type: MaterialType.transparency,
                child: Text(
                  snapshot.hasError
                      ? 'Detalle de inspección'
                      : '${detail?['title'] ?? widget.title}',
                  style: Theme.of(context).textTheme.titleLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          body: _body(snapshot),
        );
      },
    );
  }

  Widget _body(AsyncSnapshot<Map<String, dynamic>> snapshot) {
    final loading = snapshot.connectionState != ConnectionState.done;
    final detail = snapshot.data;
    if (detail == null) {
      return loading
          ? const LoadingView(message: 'Cargando inspección…')
          : _error(snapshot.error);
    }
    return _content(detail, refreshing: loading);
  }

  Widget _content(Map<String, dynamic> detail, {required bool refreshing}) {
    final photos = (detail['evidences'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .where(
          (photo) =>
              photo['type'] == 'foto' &&
              '${photo['mimeType']}'.startsWith('image/'),
        )
        .toList();
    // El API entrega el historial en orden cronológico.
    final history = (detail['history'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final hasCoordinates =
        detail['latitude'] != null && detail['longitude'] != null;
    final fields = {
      'Folio': detail['folio'],
      'Descripción': detail['description'],
      'Prioridad': detail['priority'],
      'Categoría': _name(detail['category']),
      'Creada por': _name(detail['createdBy']),
      'Operador asignado': _name(detail['assignedTo']) ?? 'Sin asignar',
      'Inclinación': detail['tiltDegrees'] == null
          ? null
          : '${detail['tiltDegrees']}°',
      'Creación': _date(detail['createdAt']),
      'Asignación': _date(detail['assignedAt']),
      'Inicio': _date(detail['startedAt']),
      'Finalización': _date(detail['finishedAt']),
      'Cancelación': _date(detail['cancelledAt']),
      if (detail['status'] == 'finalizada') ...{
        'Resultado de revisión': detail['reviewResult'],
        'Condición final': detail['finalCondition'],
      },
    };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (refreshing) const LinearProgressIndicator(),
        _heading('Datos'),
        InspectionStatusBadge(status: detail['status']),
        for (final field in fields.entries)
          if (field.value != null) Text('${field.key}: ${field.value}'),
        InspectionActions(
          api: widget.api,
          inspection: detail,
          handleApiError: widget.handleApiError,
          onChanged: _statusChanged,
          // Mientras se recarga, las acciones visibles son del estado anterior.
          enabled: !refreshing,
        ),
        _heading('Ubicación'),
        Text('Edificio: ${detail['building'] ?? 'Sin dato'}'),
        Text('Área: ${detail['area'] ?? 'Sin dato'}'),
        if (detail['reference'] != null)
          Text('Referencia: ${detail['reference']}'),
        if (hasCoordinates) ...[
          Text('Latitud: ${detail['latitude']}'),
          Text('Longitud: ${detail['longitude']}'),
        ] else
          const Text('Sin coordenadas registradas.'),
        _heading('Fotos'),
        if (photos.isEmpty) const Text('No hay fotos.'),
        for (final photo in photos)
          _EvidencePhoto(
            key: ValueKey(photo['id']),
            api: widget.api,
            photo: photo,
            handleApiError: widget.handleApiError,
          ),
        _heading('Historial'),
        if (history.isEmpty) const Text('No hay movimientos registrados.'),
        for (final entry in history) _historyEntry(entry),
      ],
    );
  }

  Widget _historyEntry(Map<String, dynamic> entry) {
    final previousStatus = entry['previousStatus'];
    final newStatus = entry['newStatus'];
    final comment = entry['comment'];
    final date = _date(entry['createdAt']);
    final lines = <String>[];

    if (newStatus != null) {
      final previousLabel = previousStatus == null
          ? 'Sin estado previo'
          : inspectionStatus(previousStatus);
      lines.add('$previousLabel → ${inspectionStatus(newStatus)}');
    }
    if (comment != null) lines.add('$comment');
    lines.add(_name(entry['changedBy']) ?? 'Autor sin registrar');
    if (date != null) lines.add(date);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.history),
      title: Text('${entry['action']}'),
      subtitle: Text(lines.join('\n')),
    );
  }

  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
  );
}

String? _name(Object? person) =>
    person is Map ? person['name']?.toString() : null;

String? _date(Object? value) {
  if (value == null) return null;
  final date = DateTime.tryParse('$value')?.toLocal();
  if (date == null) return '$value';
  final time =
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';
  return '${date.day}/${date.month}/${date.year} $time';
}

class _EvidencePhoto extends StatefulWidget {
  const _EvidencePhoto({
    super.key,
    required this.api,
    required this.photo,
    required this.handleApiError,
  });

  final ApiClient api;
  final Map<String, dynamic> photo;
  final Future<bool> Function(ApiException) handleApiError;

  @override
  State<_EvidencePhoto> createState() => _EvidencePhotoState();
}

class _EvidencePhotoState extends State<_EvidencePhoto> {
  late final Future<Uint8List?> _download = _downloadPhoto();
  Uint8List? _photoBytes;

  Future<Uint8List?> _downloadPhoto() async {
    final path = widget.photo['filePath'];
    if (path is! String) return null;
    try {
      final bytes = await widget.api.downloadFile(path);
      if (!mounted) return null;
      final mimeType = widget.photo['mimeType'];
      final isHeic = mimeType == 'image/heic' || mimeType == 'image/heif';
      final preview = isHeic
          ? await InspectionPhoto.decodeHeicPreview(bytes)
                .timeout(const Duration(seconds: 20))
          : bytes;
      if (!mounted) return null;
      _photoBytes = preview;
      return preview;
    } on ApiException catch (error) {
      if (error.statusCode == 401) await widget.handleApiError(error);
      return null;
    }
  }

  @override
  void dispose() {
    final bytes = _photoBytes;
    if (bytes != null) MemoryImage(bytes).evict();
    super.dispose();
  }

  Widget _preview(AsyncSnapshot<Uint8List?> snapshot, String title) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const LoadingView();
    }
    final bytes = snapshot.data;
    if (bytes == null) return const _PhotoPlaceholder();

    return Image.memory(
      bytes,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const _PhotoPlaceholder(),
      frameBuilder: (context, image, frame, loaded) {
        if (frame == null) return image;
        return InkWell(onTap: () => _openPhoto(bytes, title), child: image);
      },
    );
  }

  void _openPhoto(Uint8List bytes, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: Image.memory(
                bytes,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const _PhotoPlaceholder(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = '${widget.photo['originalName'] ?? 'Foto'}';
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 180,
            child: FutureBuilder<Uint8List?>(
              future: _download,
              builder: (context, snapshot) => _preview(snapshot, title),
            ),
          ),
          ListTile(
            title: Text(title),
            subtitle: Text(
              [
                if (widget.photo['description'] != null)
                  '${widget.photo['description']}',
                'Subida por ${_name(widget.photo['uploadedBy']) ?? 'autor sin registrar'}',
              ].join('\n'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined),
          Text('Foto no disponible'),
        ],
      ),
    );
  }
}
