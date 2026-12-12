import 'package:dio/dio.dart';

import '../error/failure.dart';

Failure mapDioFailure(DioException error) {
  final data = error.response?.data;
  if (data is Map<String, dynamic>) {
    final envelope = data['error'] is Map<String, dynamic>
        ? data['error'] as Map<String, dynamic>
        : data;
    final code = envelope['code']?.toString();
    final details = envelope['details'];
    final fieldErrors = <String, String>{};
    if (details is List) {
      for (final detail in details) {
        if (detail is Map<String, dynamic>) {
          final field = detail['field']?.toString().replaceFirst(
            RegExp(r'^(body|query|params)\.'),
            '',
          );
          final text = _localizedFieldMessage(detail['message']?.toString());
          if (field != null && text != null) fieldErrors[field] = text;
        }
      }
    }
    return Failure(
      message: _localizedMessage(code, envelope['message']?.toString()),
      code: code,
      fieldErrors: fieldErrors,
    );
  }
  if (error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      error.type == DioExceptionType.connectionError) {
    return const Failure(
      message: 'Connexion impossible. Vérifiez votre réseau puis réessayez.',
      code: 'NETWORK_ERROR',
    );
  }
  return const Failure(
    message: 'Le service est momentanément indisponible. Réessayez.',
    code: 'SERVER_ERROR',
  );
}

String _localizedMessage(String? code, String? fallback) => switch (code) {
  'INVALID_CREDENTIALS' => 'E-mail ou mot de passe incorrect.',
  'EMAIL_TAKEN' => 'Cette adresse e-mail est déjà utilisée.',
  'ACCOUNT_LOCKED' => 'Trop de tentatives. Réessayez dans quelques minutes.',
  'ACCOUNT_DISABLED' => 'Ce compte a été désactivé.',
  'FORBIDDEN' => 'Vous n’avez pas les droits nécessaires pour cette action.',
  'OWNER_PROTECTED' =>
    'Cette action est réservée au propriétaire de la clinique.',
  'LAST_ADMIN' =>
    'La clinique doit conserver au moins un administrateur actif.',
  'CLINIC_NOT_ACTIVE' =>
    'Cette clinique n’est pas encore active. Contactez l’administrateur.',
  'CLINIC_CLOSED' => 'La clinique est actuellement fermée.',
  'VALIDATION_ERROR' => 'Vérifiez les informations saisies.',
  'QUEUE_PAUSED' => 'La file est temporairement en pause.',
  'QUEUE_EMPTY' => 'Aucun patient n’attend actuellement.',
  'TICKET_ALREADY_ACTIVE' =>
    'Ce patient possède déjà un ticket actif dans cette clinique.',
  'NO_ACTIVE_TICKET' => 'Aucun ticket actif n’a été trouvé.',
  'INVALID_TICKET_STATUS' =>
    'Le statut de ce ticket a changé. Actualisez la file.',
  'WALK_IN_PHONE_TAKEN' =>
    'Un ticket actif existe déjà pour ce numéro de téléphone.',
  'ALREADY_CHECKED_IN' => 'Cette arrivée a déjà été enregistrée.',
  'NOT_TODAY' => 'Seuls les rendez-vous du jour peuvent être enregistrés.',
  'INVALID_QR' => 'Ce code QR est invalide ou a expiré.',
  'DOCTOR_PROFILE_MISSING' => 'Aucun profil médecin n’est associé à ce compte.',
  'SLOT_TAKEN' => 'Ce créneau vient d’être réservé. Choisissez-en un autre.',
  'SLOT_IN_PAST' => 'Ce créneau est déjà passé. Choisissez un autre horaire.',
  'OUT_OF_SCHEDULE' => 'Ce créneau ne fait plus partie du planning du médecin.',
  'PAST_DATE' => 'La date choisie est passée. Choisissez une date future.',
  'APPOINTMENT_OVERLAP' => 'Vous avez déjà un rendez-vous à cette heure.',
  'APPOINTMENT_LIMIT' =>
    'Vous avez atteint le nombre maximal de rendez-vous actifs.',
  'APPOINTMENT_IN_PAST' =>
    'Ce rendez-vous est déjà passé et ne peut plus être annulé.',
  'INVALID_STATUS_TRANSITION' =>
    'Cette action n’est plus possible pour ce rendez-vous.',
  'REVERT_WINDOW_EXPIRED' =>
    'Le délai de 60 secondes pour annuler cet appel est dépassé.',
  'BATCH_WINDOW_EXPIRED' =>
    'Le délai de 60 secondes pour annuler ces modifications est dépassé.',
  'INVALID_RESET_TOKEN' =>
    'Ce lien de réinitialisation est invalide ou a expiré.',
  _ => fallback ?? 'Une erreur est survenue. Réessayez.',
};

String? _localizedFieldMessage(String? message) => switch (message) {
  'Enter a valid email address' => 'Adresse e-mail invalide.',
  'Email must be a valid address' => 'Adresse e-mail invalide.',
  'Password must be at least 8 characters' =>
    'Le mot de passe doit contenir au moins 8 caractères.',
  'Password must be at most 72 characters' =>
    'Le mot de passe ne peut pas dépasser 72 caractères.',
  'Name must be at least 2 characters' =>
    'Le nom doit contenir au moins 2 caractères.',
  _ => message,
};
