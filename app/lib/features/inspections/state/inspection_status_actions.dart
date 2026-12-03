import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import 'inspection_form_state.dart';

enum InspectionAction {
  assign('Asignar', 'asignada'),
  start('Iniciar', 'en_proceso'),
  finish('Finalizar', 'finalizada'),
  cancel('Cancelar', 'cancelada');

  const InspectionAction(this.label, this.status);

  final String label;
  final String status;
}

const finalConditions = {
  'buena': 'Buena',
  'regular': 'Regular',
  'mala': 'Mala',
  'reemplazada': 'Reemplazada',
};

const minReviewResultLength = 10;

const finalizationRule =
    'Para finalizar se requieren el resultado de la revisión '
    '(mínimo $minReviewResultLength caracteres) y la condición final.';

/// Acciones que la API acepta para el estado y el rol (mismas reglas que
/// `PATCH /inspections/:id/status`). Finalizada y cancelada no tienen ninguna.
List<InspectionAction> inspectionActions(
  User user,
  Map<String, dynamic> inspection,
) {
  final status = inspection['status'];
  if (!user.isOperator) {
    final owner = inspection['createdBy'];
    final isOwner = owner is Map && owner['id'] == user.id;
    return status == 'pendiente' && isOwner
        ? const [InspectionAction.cancel]
        : const [];
  }
  return switch (status) {
    'pendiente' => const [InspectionAction.assign, InspectionAction.cancel],
    'asignada' => const [InspectionAction.start, InspectionAction.cancel],
    'en_proceso' => const [InspectionAction.finish, InspectionAction.cancel],
    _ => const [],
  };
}

bool canCancelInspection(User user, Map<String, dynamic> inspection) =>
    inspectionActions(user, inspection).contains(InspectionAction.cancel);

/// La API recorta los espacios antes de contar los caracteres.
bool isValidReviewResult(String value) =>
    value.trim().length >= minReviewResultLength;

String statusChangeError(ApiException error) => switch (error.code) {
  'INVALID_TRANSITION' =>
    'Otro usuario cambió el estado de esta inspección. '
        'Se muestran los datos actuales.',
  _ => inspectionError(error),
};
