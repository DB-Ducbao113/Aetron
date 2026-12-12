class PasswordSecurityResult {
  final bool isMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasNumber;
  final bool hasSpecialChar;
  final bool notContainsUsername;

  const PasswordSecurityResult({
    required this.isMinLength,
    required this.hasUppercase,
    required this.hasLowercase,
    required this.hasNumber,
    required this.hasSpecialChar,
    this.notContainsUsername = true,
  });

  bool get isValid =>
      isMinLength &&
      hasUppercase &&
      hasLowercase &&
      hasNumber &&
      hasSpecialChar &&
      notContainsUsername;

  int get score {
    int count = 0;
    if (isMinLength) count++;
    if (hasUppercase) count++;
    if (hasLowercase) count++;
    if (hasNumber) count++;
    if (hasSpecialChar) count++;
    if (notContainsUsername) count++;
    return count;
  }
}

PasswordSecurityResult evaluatePasswordSecurity(
  String password, {
  String? username,
}) {
  final cleanUsername = username?.trim().toLowerCase() ?? '';
  final hasUsernameConflict =
      cleanUsername.length >= 3 &&
      password.toLowerCase().contains(cleanUsername);

  return PasswordSecurityResult(
    isMinLength: password.length >= 8,
    hasUppercase: RegExp(r'[A-Z]').hasMatch(password),
    hasLowercase: RegExp(r'[a-z]').hasMatch(password),
    hasNumber: RegExp(r'[0-9]').hasMatch(password),
    hasSpecialChar: RegExp(
      r'[!@#$%^&*(),.?":{}|<>_\-+=\\/\[\]]',
    ).hasMatch(password),
    notContainsUsername: !hasUsernameConflict,
  );
}
