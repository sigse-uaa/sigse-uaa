import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../data/inspection_photo.dart';
import 'inspection_form_state.dart';

class InspectionSubmission {
  InspectionSubmission(this.api, this.handleApiError);

  final ApiClient api;
  final Future<bool> Function(ApiException) handleApiError;

  Map<String, dynamic>? saved;
  bool busy = false;
  String? uploadError;

  Future<Map<String, dynamic>?> submit({
    required Future<Map<String, dynamic>?> Function() save,
    required InspectionPhoto? photo,
    required String description,
  }) async {
    if (busy) return null;
    busy = true;
    uploadError = null;
    try {
      saved ??= await save();
      final inspection = saved;
      if (inspection == null || photo == null) return inspection;
      final note = description.trim();
      await api.uploadFile(
        '/inspections/${inspection['id']}/evidences',
        bytes: photo.bytes,
        filename: photo.name,
        fields: {if (note.isNotEmpty) 'description': note},
      );
      return inspection;
    } on ApiException catch (error) {
      if (await handleApiError(error)) return null;
      uploadError = switch (error.statusCode) {
        413 => 'La foto supera el límite de 8 MiB.',
        415 => 'El servidor no acepta esta imagen. Elige una foto JPG, PNG, WebP o HEIC.',
        _ => inspectionError(error),
      };
      return null;
    } finally {
      busy = false;
    }
  }
}
