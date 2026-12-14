import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_sanitizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final vi in [false, true]) {
    test('unknown registration provider error is generic vi=$vi', () {
      expect(
        mapRegisterAuthError('synthetic-provider-detail', isVi: vi),
        genericRegisterError(vi),
      );
      expect(
        mapRegisterAuthError('user already registered', isVi: vi),
        vi
            ? 'Tên đăng nhập này đã được sử dụng.'
            : 'This username is already registered.',
      );
    });
  }
  test('login mapper localizes unknown errors safely', () {
    expect(
      mapLoginAuthError('synthetic-provider-detail', isVi: false),
      'Could not sign in right now. Please check your credentials.',
    );
    expect(
      mapLoginAuthError('synthetic-provider-detail', isVi: true),
      'Không thể đăng nhập lúc này. Vui lòng kiểm tra lại thông tin.',
    );
  });
}
