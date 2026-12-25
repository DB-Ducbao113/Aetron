import 'package:fitness_exercise_application/core/localization/app_translations.dart';

enum HistoryRange { all, week, month, year }

extension HistoryRangeX on HistoryRange {
  String getLabel(AppLanguage lang) {
    switch (this) {
      case HistoryRange.all:
        return lang == AppLanguage.vi ? 'Tất cả' : 'All';
      case HistoryRange.week:
        return AppTranslations.get('week', lang);
      case HistoryRange.month:
        return AppTranslations.get('month', lang);
      case HistoryRange.year:
        return AppTranslations.get('year', lang);
    }
  }
}
