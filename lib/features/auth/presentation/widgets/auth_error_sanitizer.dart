final RegExp _controlCharsPattern = RegExp(r'[\r\n\x00-\x1F\x7F]');
final RegExp _tracePattern = RegExp(
  r'(#\d+\s|package:|\.dart:|[a-z][a-z0-9+.-]*://|mailto:)',
  caseSensitive: false,
);
final RegExp _sensitivePattern = RegExp(
  r'(token|bearer|jwt|apikey|api_key|secret|authorization|password|aetron\.local|postgrest|socketexception|clientexception|exception:)',
  caseSensitive: false,
);
const int _maxFriendlyErrorLength = 140;

String genericSignInError(bool isVi) => isVi
    ? 'Không thể đăng nhập lúc này. Vui lòng kiểm tra lại thông tin.'
    : 'Could not sign in right now. Please check your credentials.';

String googleSignInError(bool isVi) => isVi
    ? 'Không thể hoàn tất đăng nhập Google. Vui lòng thử lại.'
    : 'Google Sign-In could not be completed. Please try again.';

String genericRegisterError(bool isVi) => isVi
    ? 'Không thể hoàn tất đăng ký. Vui lòng thử lại.'
    : 'Registration could not be completed. Please try again.';

String sanitizeAuthErrorMessage(String raw, {required String fallback}) {
  if (_controlCharsPattern.hasMatch(raw)) {
    return fallback;
  }
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.length > _maxFriendlyErrorLength) {
    return fallback;
  }
  if (_tracePattern.hasMatch(trimmed)) {
    return fallback;
  }
  if (trimmed.contains('eyJ') || _sensitivePattern.hasMatch(trimmed)) {
    return fallback;
  }
  return trimmed;
}

bool _isExpiredRecoveryMessage(String lower) {
  final hasLinkTerm =
      lower.contains('reset link') ||
      lower.contains('khôi phục') ||
      lower.contains('otp');
  final hasExpiryTerm =
      lower.contains('expired') ||
      lower.contains('invalid') ||
      lower.contains('hết hạn') ||
      lower.contains('không hợp lệ');
  return hasLinkTerm && hasExpiryTerm;
}

String? mapInitialLoginError(String? raw, {required bool isVi}) {
  if (raw == null || raw.trim().isEmpty) {
    return null;
  }
  final fallback = genericSignInError(isVi);
  if (_controlCharsPattern.hasMatch(raw)) {
    return fallback;
  }
  if (_isExpiredRecoveryMessage(raw.trim().toLowerCase())) {
    return isVi
        ? 'Đường dẫn khôi phục mật khẩu đã hết hạn hoặc không hợp lệ. Vui lòng yêu cầu lại.'
        : 'Password reset link has expired or is invalid. Please request a new one.';
  }
  final sanitized = sanitizeAuthErrorMessage(raw, fallback: fallback);
  return sanitized.toLowerCase().contains('email') ? fallback : sanitized;
}

String mapLoginAuthError(String raw, {required bool isVi}) {
  final lower = raw.toLowerCase();
  if (lower.contains('invalid login credentials')) {
    return isVi
        ? 'Tên đăng nhập hoặc mật khẩu không chính xác.'
        : 'Invalid username or password.';
  }
  if (lower.contains('email not confirmed')) {
    return isVi
        ? 'Tài khoản chưa được kích hoạt.'
        : 'This account has not been confirmed yet.';
  }
  final fallback = genericSignInError(isVi);
  final sanitized = sanitizeAuthErrorMessage(raw, fallback: fallback);
  return sanitized.toLowerCase().contains('email') ? fallback : sanitized;
}

String mapRegisterAuthError(String raw, {required bool isVi}) {
  final lower = raw.toLowerCase();
  if (lower.contains('user already registered') ||
      lower.contains('already exists') ||
      lower.contains('already registered')) {
    return isVi
        ? 'Tên đăng nhập này đã được sử dụng.'
        : 'This username is already registered.';
  }
  final fallback = genericRegisterError(isVi);
  final sanitized = sanitizeAuthErrorMessage(raw, fallback: fallback);
  return sanitized.toLowerCase().contains('email') ? fallback : sanitized;
}

String mapRegisterGenericError(Object error, {required bool isVi}) {
  final text = error.toString().toLowerCase();
  final isNetwork =
      text.contains('socketexception') ||
      text.contains('clientexception') ||
      text.contains('connection failed') ||
      text.contains('network');
  if (isNetwork) {
    return isVi
        ? 'Lỗi kết nối mạng: Không thể kết nối tới máy chủ. Vui lòng kiểm tra mạng.'
        : 'Network error: Unable to reach the server. Please check your connection.';
  }
  return genericRegisterError(isVi);
}

String mapPasswordUpdateAuthError(
  String raw, {
  required bool isVi,
  required String fallback,
}) {
  if (_controlCharsPattern.hasMatch(raw)) {
    return fallback;
  }
  final lower = raw.trim().toLowerCase();
  if (lower.contains('different from the old password') ||
      lower.contains('same_password') ||
      lower.contains('same password')) {
    return isVi
        ? 'Mật khẩu mới phải khác mật khẩu hiện tại.'
        : 'New password must be different from your previous password.';
  }
  if (lower.contains('weak') ||
      lower.contains('short') ||
      lower.contains('at least')) {
    return isVi
        ? 'Mật khẩu chưa đạt yêu cầu bảo mật tối thiểu.'
        : 'Password does not meet minimum security requirements.';
  }
  return sanitizeAuthErrorMessage(raw, fallback: fallback);
}
