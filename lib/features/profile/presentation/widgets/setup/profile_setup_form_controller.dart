import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_validators.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class ProfileSetupFieldBundle {
  ProfileSetupFieldBundle({required String initialDisplayName})
    : displayName = TextEditingController(text: initialDisplayName),
      weight = TextEditingController(),
      height = TextEditingController(),
      heightFeet = TextEditingController(),
      heightInches = TextEditingController(),
      age = TextEditingController();

  final TextEditingController displayName;
  final TextEditingController weight;
  final TextEditingController height;
  final TextEditingController heightFeet;
  final TextEditingController heightInches;
  final TextEditingController age;
  String? _initialAge;

  final FocusNode displayNameFocus = FocusNode();
  final FocusNode weightFocus = FocusNode();
  final FocusNode heightFocus = FocusNode();
  final FocusNode heightFeetFocus = FocusNode();
  final FocusNode heightInchesFocus = FocusNode();
  final FocusNode ageFocus = FocusNode();

  List<FocusNode> get numericFocusNodes => [
    weightFocus,
    heightFocus,
    heightFeetFocus,
    heightInchesFocus,
    ageFocus,
  ];

  List<TextEditingController> get biometricControllers => [
    weight,
    height,
    heightFeet,
    heightInches,
    age,
  ];

  void _clearBiometrics() {
    weight.text = '';
    height.text = '';
    heightFeet.text = '';
    heightInches.text = '';
    age.text = '';
  }

  double? _resolveDisplayWeight(UserProfile profile, bool useMetricUnits) {
    if (!profile.weightKg.isFinite || profile.weightKg <= 0) {
      return null;
    }
    return useMetricUnits
        ? profile.weightKg
        : convertWeightValue(profile.weightKg, toMetric: false);
  }

  void populate(UserProfile? profile, bool useMetricUnits) {
    if (profile == null) {
      _clearBiometrics();
      _initialAge = null;
      return;
    }
    final displayWeight = _resolveDisplayWeight(profile, useMetricUnits);
    weight.text = displayWeight == null
        ? ''
        : formatProfileNumericValue(displayWeight);
    final validHeight = profile.heightCm.isFinite && profile.heightCm > 0;
    height.text = validHeight
        ? formatProfileNumericValue(profile.heightCm)
        : '';
    final (feet, inches) = validHeight
        ? convertHeightCmToFeetInches(profile.heightCm)
        : (0, 0);
    final hasImperial = feet > 0 || inches > 0;
    heightFeet.text = hasImperial ? '$feet' : '';
    heightInches.text = hasImperial ? '$inches' : '';
    final validAge = profile.age >= 10 && profile.age <= 120;
    age.text = validAge ? '${profile.age}' : '';
    _initialAge = age.text;
  }

  void _convertWeightField({required bool toMetric}) {
    final normalized = weight.text.trim().replaceAll(',', '.');
    final parsed = double.tryParse(normalized);
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return;
    }
    final converted = convertWeightValue(parsed, toMetric: toMetric);
    if (converted == null || !converted.isFinite || converted <= 0) {
      return;
    }
    final formatted = formatProfileNumericValue(converted);
    if (formatted.isNotEmpty) {
      weight.text = formatted;
    }
  }

  void _convertImperialHeightToMetric() {
    final feetRaw = heightFeet.text.trim();
    final inchesRaw = heightInches.text.trim().replaceAll(',', '.');
    final feet = feetRaw.isEmpty ? 0 : int.tryParse(feetRaw, radix: 10);
    final inches = inchesRaw.isEmpty ? 0.0 : double.tryParse(inchesRaw);
    if (feet == null || inches == null || feet < 0) {
      return;
    }
    if (!inches.isFinite || inches < 0 || (feet == 0 && inches == 0)) {
      return;
    }
    final cm = convertFeetInchesToCm(feet, inches);
    if (cm == null || !cm.isFinite || cm <= 0) {
      return;
    }
    final formatted = formatProfileNumericValue(cm);
    if (formatted.isNotEmpty) {
      height.text = formatted;
    }
  }

  void _convertMetricHeightToImperial() {
    final normalized = height.text.trim().replaceAll(',', '.');
    final heightCm = double.tryParse(normalized);
    if (heightCm == null || !heightCm.isFinite || heightCm <= 0) {
      return;
    }
    final (feet, inches) = convertHeightCmToFeetInches(heightCm);
    if (feet > 0 || inches > 0) {
      heightFeet.text = '$feet';
      heightInches.text = '$inches';
    }
  }

  void convertDisplayedUnits({required bool toMetric}) {
    _convertWeightField(toMetric: toMetric);
    if (toMetric) {
      _convertImperialHeightToMetric();
      return;
    }
    _convertMetricHeightToImperial();
  }

  UserProfile buildUserProfile({
    required User user,
    required UserProfile? existing,
    required bool useMetricUnits,
    required String gender,
  }) {
    if (existing != null && existing.userId != user.id) {
      throw StateError('Profile ownership mismatch');
    }
    final cleanWeight = weight.text.trim().replaceAll(',', '.');
    final cleanHeight = height.text.trim().replaceAll(',', '.');
    final cleanFeet = heightFeet.text.trim();
    final cleanInches = heightInches.text.trim().replaceAll(',', '.');
    final parsedAge = int.parse(age.text.trim(), radix: 10);
    final enteredWeight = double.parse(cleanWeight);
    final heightCm = useMetricUnits
        ? double.parse(cleanHeight)
        : convertFeetInchesToCm(
            int.parse(cleanFeet, radix: 10),
            double.parse(cleanInches),
          );
    final weightKg = useMetricUnits
        ? enteredWeight
        : convertWeightValue(enteredWeight, toMetric: true);
    final invalidHeight =
        heightCm == null ||
        !heightCm.isFinite ||
        heightCm < 100 ||
        heightCm > 250 ||
        (!useMetricUnits &&
            validateImperialHeight(cleanFeet, cleanInches, false) != null);
    final invalidWeight =
        weightKg == null || !weightKg.isFinite || weightKg <= 0;
    final invalidAge = parsedAge < 10 || parsedAge > 120;
    if (invalidHeight || invalidWeight || invalidAge) {
      throw const FormatException('Invalid numeric profile values');
    }
    final now = DateTime.now();
    return UserProfile(
      id: existing?.id ?? const Uuid().v4(),
      userId: user.id,
      weightKg: weightKg,
      heightCm: heightCm,
      dateOfBirth:
          existing?.dateOfBirth != null && age.text.trim() == _initialAge
          ? existing!.dateOfBirth
          : approximateDateOfBirth(parsedAge),
      legacyAge: parsedAge,
      gender: normalizeSetupGender(gender),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      avatarUrl: existing?.avatarUrl,
    );
  }

  void dispose() {
    displayNameFocus.dispose();
    weightFocus.dispose();
    heightFocus.dispose();
    heightFeetFocus.dispose();
    heightInchesFocus.dispose();
    ageFocus.dispose();
    displayName.dispose();
    weight.dispose();
    height.dispose();
    heightFeet.dispose();
    heightInches.dispose();
    age.dispose();
  }
}
