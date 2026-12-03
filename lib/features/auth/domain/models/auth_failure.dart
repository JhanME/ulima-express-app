import '../../../../core/network/api_exception.dart';

class AuthFailure extends ApiException {
  const AuthFailure({
    required super.message,
    super.statusCode,
    super.code,
    super.retryAfter,
    super.traceId,
  });

  factory AuthFailure.fromApi(ApiException error) => AuthFailure(
    statusCode: error.statusCode,
    code: error.code,
    retryAfter: error.retryAfter,
    traceId: error.traceId,
    message: switch (error.code) {
      'INVALID_INSTITUTIONAL_EMAIL' =>
        'Ingresa tu correo institucional de la Universidad de Lima.',
      'VALIDATION_ERROR' => 'Revisa los datos e inténtalo de nuevo.',
      'EMAIL_ALREADY_REGISTERED' || 'EMAIL_ALREADY_EXISTS' =>
        'Ese correo ya está registrado. Inicia sesión o recupera el acceso.',
      'INVALID_CODE' =>
        'El código no es correcto. Revísalo e inténtalo de nuevo.',
      'CODE_EXPIRED' =>
        'El código venció o ya no es válido. Solicita uno nuevo.',
      'CODE_ATTEMPTS_EXCEEDED' =>
        'Se agotaron los intentos para este código. Solicita uno nuevo.',
      'EMAIL_ALREADY_VERIFIED' =>
        'La cuenta ya está verificada. Puedes iniciar sesión.',
      'ACCOUNT_NOT_VERIFIED' =>
        'Verifica tu correo institucional antes de iniciar sesión.',
      'ACCOUNT_DISABLED' => 'Tu cuenta está deshabilitada. Contacta a soporte.',
      'INVALID_CREDENTIALS' => 'El correo o la contraseña no son correctos.',
      'MAIL_DELIVERY_FAILED' =>
        'No pudimos enviar el correo. Solicita un código más tarde.',
      'TIMEOUT' => 'La solicitud tardó demasiado. Intenta nuevamente.',
      'NETWORK_ERROR' => 'Revisa tu conexión a internet e inténtalo de nuevo.',
      'LOGIN_RATE_LIMITED' ||
      'VERIFICATION_RESEND_RATE_LIMITED' ||
      'PASSWORD_RESET_RATE_LIMITED' =>
        'Demasiados intentos. Espera antes de continuar.',
      _ => switch (error.statusCode) {
        401 => 'El correo o la contraseña no son correctos.',
        429 => 'Demasiados intentos. Espera antes de continuar.',
        500 || 502 || 503 || 504 =>
          'El servicio no está disponible por el momento. Intenta nuevamente.',
        _ => 'No pudimos completar la solicitud. Intenta nuevamente.',
      },
    },
  );
}
