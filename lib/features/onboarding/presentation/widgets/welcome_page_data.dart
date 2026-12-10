import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';

const int kWelcomePageCount = 4;

enum WelcomeHeroType { runner, tracking, analysis, achievements }

class WelcomePageData {
  const WelcomePageData({
    required this.step,
    required this.eyebrow,
    required this.titlePrefix,
    required this.titleAccent,
    required this.titleSuffix,
    required this.description,
    required this.heroType,
    required this.centerIcon,
  });

  final String step;
  final String eyebrow;
  final String titlePrefix;
  final String titleAccent;
  final String titleSuffix;
  final String description;
  final WelcomeHeroType heroType;
  final BladeIconName centerIcon;
}

const List<WelcomePageData> _viPages = [
  WelcomePageData(
    step: '01 / 04',
    eyebrow: 'Aetron',
    titlePrefix: 'Nâng tầm\nhiệu suất ',
    titleAccent: 'mỗi ngày',
    titleSuffix: '',
    description:
        'Ghi lại buổi chạy, đạp xe và đi bộ với chỉ số rõ ràng theo thời gian thực.',
    heroType: WelcomeHeroType.runner,
    centerIcon: BladeIconName.run,
  ),
  WelcomePageData(
    step: '02 / 04',
    eyebrow: 'Lộ trình',
    titlePrefix: 'Lộ trình trực tiếp\n',
    titleAccent: 'từng chặng',
    titleSuffix: '',
    description:
        'Vẽ đường chạy ngoài trời, tự chia nhịp độ từng chặng và ước tính calo.',
    heroType: WelcomeHeroType.tracking,
    centerIcon: BladeIconName.route,
  ),
  WelcomePageData(
    step: '03 / 04',
    eyebrow: 'Phân tích',
    titlePrefix: 'Tiến độ tuần, tháng\n',
    titleAccent: 'rõ ràng',
    titleSuffix: '',
    description:
        'Tổng hợp khối lượng vận động và kỷ lục cá nhân trên một biểu đồ dễ đọc.',
    heroType: WelcomeHeroType.analysis,
    centerIcon: BladeIconName.chart,
  ),
  WelcomePageData(
    step: '04 / 04',
    eyebrow: 'Mục tiêu',
    titlePrefix: 'Giữ nhịp tập đều\n',
    titleAccent: 'mỗi tuần',
    titleSuffix: '',
    description:
        'Đặt mục tiêu quãng đường, số buổi hoặc calo và theo dõi chuỗi ngày tập.',
    heroType: WelcomeHeroType.achievements,
    centerIcon: BladeIconName.trophy,
  ),
];

const List<WelcomePageData> _enPages = [
  WelcomePageData(
    step: '01 / 04',
    eyebrow: 'Aetron',
    titlePrefix: 'Train smarter\nevery ',
    titleAccent: 'session',
    titleSuffix: '',
    description:
        'Track runs, rides, and walks with crisp live metrics and clear splits.',
    heroType: WelcomeHeroType.runner,
    centerIcon: BladeIconName.run,
  ),
  WelcomePageData(
    step: '02 / 04',
    eyebrow: 'Route map',
    titlePrefix: 'Live routes and\n',
    titleAccent: 'split pacing',
    titleSuffix: '',
    description:
        'Map outdoor sessions with automatic distance splits and calorie estimates.',
    heroType: WelcomeHeroType.tracking,
    centerIcon: BladeIconName.route,
  ),
  WelcomePageData(
    step: '03 / 04',
    eyebrow: 'Analytics',
    titlePrefix: 'Clear insights\nfor ',
    titleAccent: 'progress',
    titleSuffix: '',
    description: 'Review weekly volume trends and personal bests at a glance.',
    heroType: WelcomeHeroType.analysis,
    centerIcon: BladeIconName.chart,
  ),
  WelcomePageData(
    step: '04 / 04',
    eyebrow: 'Goals & streaks',
    titlePrefix: 'Build steady\n',
    titleAccent: 'weekly momentum',
    titleSuffix: '',
    description:
        'Set distance, session, or calorie goals and keep your streak moving.',
    heroType: WelcomeHeroType.achievements,
    centerIcon: BladeIconName.trophy,
  ),
];

List<WelcomePageData> welcomePagesFor({required bool isVi}) =>
    isVi ? _viPages : _enPages;
