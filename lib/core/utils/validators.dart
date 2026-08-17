/// Pure form validators. Kept framework-free so the same functions validate
/// the same inputs on web or desktop if those targets are ever added.
class Validators {
  const Validators._();

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  static final RegExp _phoneRegex = RegExp(r'^\+?[0-9]{8,15}$');

  static final RegExp _nipRegex = RegExp(r'^[0-9]{6,32}$');

  static bool isValidEmail(String value) => _emailRegex.hasMatch(value);

  static bool isValidPassword(String value) => value.length >= 8;

  static bool isValidPhone(String value) => _phoneRegex.hasMatch(value);

  static bool isValidNip(String value) =>
      _nipRegex.hasMatch(value.trim());

  static bool isNonEmpty(String? value) =>
      value != null && value.trim().isNotEmpty;

  /// Returns the first failing validator message, or null if all pass.
  static String? validateRegister({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
    required String nip,
    required String phone,
    required String? schoolId,
  }) {
    if (!isNonEmpty(fullName)) return 'Full name is required.';
    if (!isValidEmail(email)) return 'Enter a valid email.';
    if (!isValidPassword(password)) {
      return 'Password must be at least 8 characters.';
    }
    if (password != confirmPassword) return 'Passwords do not match.';
    if (!isValidNip(nip)) return 'NIP must be numeric.';
    if (!isValidPhone(phone)) return 'Enter a valid phone number.';
    if (schoolId == null || schoolId.isEmpty) return 'Pick a school.';
    return null;
  }
}
