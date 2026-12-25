import 'package:fitness_exercise_application/core/localization/app_translations.dart';

const double kPoundsPerKg = 2.2046226218;
const double kCmPerInch = 2.54;
const int kOnboardingDisplayNameMaxLength = 24;
const double _kMaxSafeIntegralDouble = 9007199254740992.0;
const double _kMaxSafeFeetDouble = 9007199254740991.0;

String formatProfileNumericValue(double value) {
  if (!value.isFinite || value.abs() >= _kMaxSafeIntegralDouble) {
    return '';
  }
  if (value == 0) {
    return '0';
  }
  if (value % 1 == 0) {
    final integral = value.toStringAsFixed(0);
    return integral == '-0' ? '0' : integral;
  }
  final fixed = value.toStringAsFixed(1);
  return fixed == '-0.0' ? '0.0' : fixed;
}

(int feet, int inches) convertHeightCmToFeetInches(double heightCm) {
  if (!heightCm.isFinite || heightCm <= 0) {
    return (0, 0);
  }
  final totalInches = heightCm / kCmPerInch;
  if (!totalInches.isFinite ||
      totalInches <= 0 ||
      totalInches >= _kMaxSafeFeetDouble) {
    return (0, 0);
  }
  final rawFeet = (totalInches / 12.0).floorToDouble();
  if (!rawFeet.isFinite || rawFeet >= _kMaxSafeFeetDouble) {
    return (0, 0);
  }
  final remaining = totalInches - rawFeet * 12.0;
  if (!remaining.isFinite) {
    return (0, 0);
  }
  var feet = rawFeet.toInt();
  var inches = remaining.round();
  if (inches == 12) {
    feet += 1;
    inches = 0;
  }
  return (feet, inches);
}

double? convertFeetInchesToCm(int feet, double inches) {
  if (feet < 0 || !inches.isFinite || inches < 0) {
    return null;
  }
  final cm = (feet.toDouble() * 12.0 + inches) * kCmPerInch;
  return cm.isFinite ? cm : null;
}

double? convertWeightValue(double weight, {required bool toMetric}) {
  if (!weight.isFinite) {
    return null;
  }
  final converted = toMetric ? weight / kPoundsPerKg : weight * kPoundsPerKg;
  return converted.isFinite ? converted : null;
}

DateTime approximateDateOfBirth(int age) {
  final now = DateTime.now();
  final targetYear = now.year - age;
  if (now.month == 2 && now.day == 29) {
    final divisibleBy4 = targetYear % 4 == 0 && targetYear % 100 != 0;
    final isLeapYear = divisibleBy4 || targetYear % 400 == 0;
    return DateTime(targetYear, 2, isLeapYear ? 29 : 28);
  }
  return DateTime(targetYear, now.month, now.day);
}

String? validateOnboardingDisplayName(String? value, bool isVi) {
  final name = value?.trim() ?? '';
  if (name.length < 2) {
    return isVi ? 'Nhập ít nhất 2 ký tự' : 'Enter at least 2 characters';
  }
  if (name.length > kOnboardingDisplayNameMaxLength) {
    return isVi ? 'Nhập tối đa 24 ký tự' : 'Use 24 characters or fewer';
  }
  return null;
}

String? validateProfileDisplayName(String? value, AppLanguage lang) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) {
    return AppTranslations.get('display_name_empty', lang);
  }
  if (trimmed.length < 2) {
    return lang == AppLanguage.vi
        ? 'Tên hiển thị phải có ít nhất 2 ký tự'
        : 'Display name must have at least 2 characters';
  }
  return null;
}

String? validateWeight(String? value, bool useMetricUnits, bool isVi) {
  if (value == null || value.trim().isEmpty) {
    return isVi ? 'Vui lòng nhập cân nặng' : 'Please enter your weight';
  }
  final weight = double.tryParse(value.trim().replaceAll(',', '.'));
  final minWeight = useMetricUnits ? 30.0 : 66.0;
  final maxWeight = useMetricUnits ? 300.0 : 661.0;
  final invalid =
      weight == null ||
      !weight.isFinite ||
      weight < minWeight ||
      weight > maxWeight;
  if (!invalid) {
    return null;
  }
  if (useMetricUnits) {
    return isVi
        ? 'Cân nặng phải từ 30-300 kg'
        : 'Weight must be between 30-300 kg';
  }
  return isVi
      ? 'Cân nặng phải từ 66-661 lb'
      : 'Weight must be between 66-661 lb';
}

String? validateHeightCm(String? value, bool isVi) {
  if (value == null || value.trim().isEmpty) {
    return isVi ? 'Vui lòng nhập chiều cao' : 'Please enter your height';
  }
  final height = double.tryParse(value.trim().replaceAll(',', '.'));
  if (height == null || !height.isFinite || height < 100 || height > 250) {
    return isVi
        ? 'Chiều cao phải từ 100-250 cm'
        : 'Height must be between 100-250 cm';
  }
  return null;
}

String? validateHeightFeet(String? value) {
  final feet = int.tryParse(value?.trim() ?? '', radix: 10);
  if (feet == null || feet < 3 || feet > 8) {
    return '3-8 ft';
  }
  return null;
}

String? validateHeightInches(String? value) {
  final cleaned = (value ?? '').trim().replaceAll(',', '.');
  final inches = double.tryParse(cleaned);
  if (inches == null || !inches.isFinite || inches < 0 || inches > 11) {
    return '0-11 in';
  }
  return null;
}

String? validateAge(String? value, bool isVi) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) {
    return isVi ? 'Vui lòng nhập tuổi' : 'Please enter your age';
  }
  final age = int.tryParse(trimmed, radix: 10);
  if (age == null || age < 10 || age > 120) {
    return isVi ? 'Tuổi phải từ 10-120' : 'Age must be between 10-120 years';
  }
  return null;
}

String? validateImperialHeight(String? feet, String? inches, bool isVi) {
  final feetError = validateHeightFeet(feet);
  if (feetError != null) return feetError;
  final inchesError = validateHeightInches(inches);
  if (inchesError != null) return inchesError;
  final cm = convertFeetInchesToCm(
    int.parse(feet!.trim()),
    double.parse(inches!.trim().replaceAll(',', '.')),
  );
  return validateHeightCm(cm?.toString(), isVi);
}
