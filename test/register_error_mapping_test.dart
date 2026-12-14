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
  test('other authentication mapper retains existing handling', () {
    expect(
      mapLoginAuthError('synthetic-provider-detail', isVi: false),
      'synthetic-provider-detail',
    );
  });
}
