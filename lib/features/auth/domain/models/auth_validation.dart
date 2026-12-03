String normalizeInstitutionalEmail(String input) => input.trim().toLowerCase();

bool isInstitutionalEmail(String input) {
  final value = normalizeInstitutionalEmail(input);
  return value.length <= 255 &&
      RegExp(r'^[^@\s]+@(aloe\.)?ulima\.edu\.pe$').hasMatch(value);
}

const institutionalEmailHint =
    'Ingresa tu correo institucional de la Universidad de Lima.';
const passwordPolicyHint =
    'Usa de 8 a 128 caracteres, con al menos una letra y un número.';

bool meetsAuthPasswordPolicy(String value) =>
    value.length >= 8 &&
    value.length <= 128 &&
    RegExp(r'[A-Za-z]').hasMatch(value) &&
    RegExp(r'[0-9]').hasMatch(value);

bool isCompleteAuthCode(String value) => RegExp(r'^[0-9]{6}$').hasMatch(value);
