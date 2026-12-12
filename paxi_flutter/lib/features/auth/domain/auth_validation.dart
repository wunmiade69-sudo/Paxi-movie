class AuthValidation {
  const AuthValidation._();

  static bool isValidEmail(String value) =>
      RegExp(r'^\S+@\S+\.\S+$').hasMatch(value.trim());

  static bool isValidPassword(String value) => value.length >= 8;

  static bool isValidDisplayName(String value) {
    final length = value.trim().length;
    return length >= 2 && length <= 80;
  }

  static bool isValidEmailCode(String value) =>
      RegExp(r'^\d{6,10}$').hasMatch(value.trim());

  static bool isValidDeviceCode(String value) =>
      RegExp(r'^\d{6}$').hasMatch(value.trim());

  static String normalizeEmail(String value) => value.trim().toLowerCase();
}
