class LoginFormCopy {
  const LoginFormCopy({
    required this.usernameLabel,
    required this.usernameHint,
    required this.passwordLabel,
    required this.passwordHint,
    required this.showPassword,
    required this.hidePassword,
    required this.forgotPassword,
    required this.signIn,
    required this.orContinueWith,
    required this.continueWithGoogle,
    required this.noAccountPrompt,
    required this.createAccount,
    required this.emptyPassword,
    required this.shortPassword,
  });

  factory LoginFormCopy.resolve(bool isVi) => isVi ? _vi : _en;

  static const LoginFormCopy _vi = LoginFormCopy(
    usernameLabel: 'Tên đăng nhập',
    usernameHint: 'Nhập tên đăng nhập',
    passwordLabel: 'Mật khẩu',
    passwordHint: 'Nhập mật khẩu của bạn',
    showPassword: 'Hiện mật khẩu',
    hidePassword: 'Ẩn mật khẩu',
    forgotPassword: 'Quên mật khẩu?',
    signIn: 'Đăng nhập',
    orContinueWith: 'Hoặc tiếp tục với',
    continueWithGoogle: 'Tiếp tục với Google',
    noAccountPrompt: 'Chưa có tài khoản?',
    createAccount: 'Tạo tài khoản',
    emptyPassword: 'Vui lòng nhập mật khẩu',
    shortPassword: 'Tối thiểu 6 ký tự',
  );

  static const LoginFormCopy _en = LoginFormCopy(
    usernameLabel: 'Username',
    usernameHint: 'Enter your username',
    passwordLabel: 'Password',
    passwordHint: 'Enter your password',
    showPassword: 'Show password',
    hidePassword: 'Hide password',
    forgotPassword: 'Forgot password?',
    signIn: 'Sign in',
    orContinueWith: 'Or continue with',
    continueWithGoogle: 'Continue with Google',
    noAccountPrompt: "Don't have an account?",
    createAccount: 'Create account',
    emptyPassword: 'Enter your password',
    shortPassword: 'Minimum 6 characters',
  );

  final String usernameLabel;
  final String usernameHint;
  final String passwordLabel;
  final String passwordHint;
  final String showPassword;
  final String hidePassword;
  final String forgotPassword;
  final String signIn;
  final String orContinueWith;
  final String continueWithGoogle;
  final String noAccountPrompt;
  final String createAccount;
  final String emptyPassword;
  final String shortPassword;
}

class RegisterFormCopy {
  const RegisterFormCopy({
    required this.usernameLabel,
    required this.usernameHint,
    required this.passwordLabel,
    required this.passwordHint,
    required this.passwordRulesHint,
    required this.confirmLabel,
    required this.confirmHint,
    required this.showPassword,
    required this.hidePassword,
    required this.recoveryNote,
    required this.createAccount,
    required this.hasAccountPrompt,
    required this.signIn,
    required this.emptyConfirm,
    required this.mismatchConfirm,
    required this.stillNeeded,
    required this.passwordValid,
    required this.confirmMismatch,
    required this.confirmInvalid,
    required this.confirmMatch,
  });

  factory RegisterFormCopy.resolve(bool isVi) => isVi ? _vi : _en;

  static const RegisterFormCopy _vi = RegisterFormCopy(
    usernameLabel: 'Tên đăng nhập',
    usernameHint: 'Nhập tên đăng nhập',
    passwordLabel: 'Mật khẩu',
    passwordHint: 'Tạo mật khẩu',
    passwordRulesHint:
        'Tối thiểu 8 ký tự, gồm chữ hoa, chữ thường, số và ký tự đặc biệt.',
    confirmLabel: 'Xác nhận mật khẩu',
    confirmHint: 'Xác nhận lại mật khẩu',
    showPassword: 'Hiện mật khẩu',
    hidePassword: 'Ẩn mật khẩu',
    recoveryNote:
        'Hãy lưu mật khẩu an toàn và bổ sung kênh khôi phục trong Hồ sơ sau khi tạo.',
    createAccount: 'Tạo tài khoản',
    hasAccountPrompt: 'Đã có tài khoản?',
    signIn: 'Đăng nhập ngay',
    emptyConfirm: 'Vui lòng xác nhận mật khẩu',
    mismatchConfirm: 'Mật khẩu không khớp',
    stillNeeded: 'Còn thiếu',
    passwordValid: 'Mật khẩu đáp ứng yêu cầu',
    confirmMismatch: 'Mật khẩu không khớp',
    confirmInvalid: 'Mật khẩu chưa đáp ứng yêu cầu',
    confirmMatch: 'Mật khẩu đã khớp',
  );

  static const RegisterFormCopy _en = RegisterFormCopy(
    usernameLabel: 'Username',
    usernameHint: 'Enter username',
    passwordLabel: 'Password',
    passwordHint: 'Create password',
    passwordRulesHint:
        'At least 8 characters with uppercase, lowercase, a number, and a special character.',
    confirmLabel: 'Confirm password',
    confirmHint: 'Confirm password',
    showPassword: 'Show password',
    hidePassword: 'Hide password',
    recoveryNote:
        'Save your password securely and add a recovery option in Profile after sign-up.',
    createAccount: 'Create account',
    hasAccountPrompt: 'Already have an account?',
    signIn: 'Sign in',
    emptyConfirm: 'Please confirm your password',
    mismatchConfirm: 'Passwords do not match',
    stillNeeded: 'Still needed',
    passwordValid: 'Password meets requirements',
    confirmMismatch: 'Passwords do not match',
    confirmInvalid: 'Password requirements not met',
    confirmMatch: 'Passwords match',
  );

  final String usernameLabel;
  final String usernameHint;
  final String passwordLabel;
  final String passwordHint;
  final String passwordRulesHint;
  final String confirmLabel;
  final String confirmHint;
  final String showPassword;
  final String hidePassword;
  final String recoveryNote;
  final String createAccount;
  final String hasAccountPrompt;
  final String signIn;
  final String emptyConfirm;
  final String mismatchConfirm;
  final String stillNeeded;
  final String passwordValid;
  final String confirmMismatch;
  final String confirmInvalid;
  final String confirmMatch;
}
