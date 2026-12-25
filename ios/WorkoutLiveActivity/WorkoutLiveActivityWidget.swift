import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

private let _kKmPerMile: Double = 1.609344
private let _kMaxDurationSeconds: Int = 359_999

private struct _AetronTheme {
  let colorScheme: ColorScheme
  let isLuminanceReduced: Bool
  let isAccented: Bool

  static let dark = _AetronTheme(
    colorScheme: .dark,
    isLuminanceReduced: false,
    isAccented: false
  )

  var isDark: Bool {
    colorScheme == .dark
  }

  var brandAccent: Color {
    Color(.systemBlue)
  }

  var ink: Color {
    .primary
  }

  var mutedInk: Color {
    .secondary
  }

  var borderColor: Color {
    if isLuminanceReduced {
      return Color.primary.opacity(0.08)
    }
    if isAccented {
      return Color.primary.opacity(0.18)
    }
    return Color.primary.opacity(isDark ? 0.16 : 0.10)
  }

  var cardFill: Color {
    if isLuminanceReduced {
      return Color.primary.opacity(0.06)
    }
    if isAccented {
      return Color.primary.opacity(0.08)
    }
    return Color.primary.opacity(isDark ? 0.12 : 0.06)
  }

  var pillFill: Color {
    if isLuminanceReduced {
      return Color.primary.opacity(0.06)
    }
    if isAccented {
      return Color.primary.opacity(0.12)
    }
    return Color.primary.opacity(isDark ? 0.12 : 0.06)
  }

  var legacyTintBackground: Color {
    isDark ? Color.black : Color(.systemGroupedBackground)
  }

  var activeEmerald: Color {
    Color(.systemGreen)
  }

  var pausedAmber: Color {
    Color(.systemOrange)
  }

  var caloriesCoral: Color {
    Color(.systemRed)
  }

  func statusColor(_ status: String) -> Color {
    switch _normalizedStatus(status) {
    case "paused":
      return pausedAmber
    case "ended":
      return brandAccent
    default:
      return activeEmerald
    }
  }
}

struct WorkoutLiveActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: WorkoutLiveActivityAttributes.self) { context in
      WorkoutLiveActivityLockScreenView(context: context)
    } dynamicIsland: { context in
      let state = context.state
      let theme = _AetronTheme.dark
      let isVi = _isVietnamese(state.languageCode)
      let isCycling = _isCycling(state.activityType)
      let metric = state.useMetricUnits
      let sportTitle = _activityTitle(state.activityType, isVi: isVi)
      let statusLabel = _statusTitle(state.status, isVi: isVi)
      let isPaused = _normalizedStatus(state.status) == "paused"

      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          HStack(spacing: 6) {
            Circle()
              .fill(theme.statusColor(state.status))
              .frame(width: 8, height: 8)
              .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
              Text(sportTitle)
                .font(.system(.caption2, design: .rounded).weight(.semibold))
                .foregroundStyle(theme.brandAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
              Text(statusLabel)
                .font(.system(.footnote, design: .rounded).weight(.bold))
                .foregroundStyle(theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            }
          }
          .padding(.leading, 4)
          .accessibilityElement(children: .combine)
        }

        DynamicIslandExpandedRegion(.trailing) {
          let heading = _primaryRateHeading(isCycling: isCycling, isVi: isVi, average: true)
          let metricValue = isCycling
            ? _speedText(state.avgSpeedKmh, useMetric: metric)
            : _paceText(state.avgSpeedKmh, useMetric: metric)

          VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
              _AetronVectorMark(size: 12, color: theme.brandAccent)
                .accessibilityHidden(true)
              Text(heading)
                .font(.system(.caption2, design: .rounded).weight(.semibold))
                .foregroundStyle(theme.mutedInk)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            }
            Text(metricValue)
              .font(.system(.subheadline, design: .rounded).weight(.heavy).monospacedDigit())
              .foregroundStyle(theme.brandAccent)
              .lineLimit(1)
              .minimumScaleFactor(0.7)
          }
          .padding(.trailing, 4)
          .accessibilityElement(children: .combine)
        }

        DynamicIslandExpandedRegion(.bottom) {
          HStack(spacing: 8) {
            _IslandDurationCapsule(
              title: isVi ? "Thời gian" : "Time",
              status: state.status,
              durationSeconds: state.durationSeconds,
              updatedAt: state.updatedAt,
              theme: theme
            )
            _IslandMetricCapsule(
              icon: _activitySymbol(state.activityType),
              title: isVi ? "Cự ly" : "Distance",
              value: _distanceText(state.distanceMeters, useMetric: metric),
              accentColor: theme.brandAccent,
              theme: theme
            )
            _IslandMetricCapsule(
              icon: "flame.fill",
              title: isVi ? "Calo" : "Calories",
              value: _caloriesText(state),
              accentColor: theme.caloriesCoral,
              theme: theme
            )
          }
          .padding(.top, 4)
        }
      } compactLeading: {
        HStack(spacing: 4) {
          Circle()
            .fill(theme.statusColor(state.status))
            .frame(width: 6, height: 6)
            .accessibilityHidden(true)
          Image(systemName: isPaused ? "pause.fill" : _activitySymbol(state.activityType))
            .font(.caption2.weight(.bold))
            .foregroundStyle(isPaused ? theme.pausedAmber : theme.brandAccent)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(sportTitle), \(statusLabel)")
      } compactTrailing: {
        Text(_distanceCompactText(state.distanceMeters, useMetric: metric))
          .font(.system(.caption, design: .rounded).weight(.bold).monospacedDigit())
          .foregroundStyle(theme.ink)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .accessibilityLabel(
            _distanceAccessibilityText(state.distanceMeters, useMetric: metric, isVi: isVi)
          )
      } minimal: {
        Group {
          if isPaused {
            Image(systemName: "pause.fill")
              .font(.caption2.weight(.bold))
              .foregroundStyle(theme.pausedAmber)
          } else {
            _AetronVectorMark(size: 14, color: theme.brandAccent)
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Aetron, \(sportTitle), \(statusLabel)")
      }
    }
    ._withSupplementalSmallFamily()
  }
}

private extension WidgetConfiguration {
  func _withSupplementalSmallFamily() -> some WidgetConfiguration {
    if #available(iOS 18.0, *) {
      return supplementalActivityFamilies([.small])
    } else {
      return self
    }
  }
}

private struct _LockScreenChromeModifier: ViewModifier {
  let theme: _AetronTheme

  func body(content: Content) -> some View {
    if #available(iOS 26.0, *) {
      content
        .activityBackgroundTint(nil)
        .activitySystemActionForegroundColor(theme.ink)
    } else {
      content
        .activityBackgroundTint(theme.legacyTintBackground)
        .activitySystemActionForegroundColor(theme.ink)
    }
  }
}

private struct WorkoutLiveActivityLockScreenView: View {
  let context: ActivityViewContext<WorkoutLiveActivityAttributes>

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
  @Environment(\.widgetRenderingMode) private var widgetRenderingMode

  var body: some View {
    let state = context.state
    let theme = _AetronTheme(
      colorScheme: colorScheme,
      isLuminanceReduced: isLuminanceReduced,
      isAccented: widgetRenderingMode == .accented
    )
    let isVi = _isVietnamese(state.languageCode)
    let isCycling = _isCycling(state.activityType)
    let metric = state.useMetricUnits
    let modeInfo = _trackingModeDisplay(state.trackingMode, isVi: isVi)
    let statusColor = theme.statusColor(state.status)

    VStack(spacing: 12) {
      HStack(alignment: .center, spacing: 8) {
        HStack(spacing: 6) {
          ZStack {
            Circle()
              .fill(statusColor.opacity(isLuminanceReduced ? 0.14 : 0.24))
              .frame(width: 14, height: 14)
            Circle()
              .fill(statusColor)
              .frame(width: 7, height: 7)
          }
          .widgetAccentable()
          .accessibilityHidden(true)

          Text(_statusTitle(state.status, isVi: isVi))
            .font(.system(.caption2, design: .rounded).weight(.bold))
            .foregroundStyle(statusColor)
            .widgetAccentable()
            .lineLimit(1)
            .minimumScaleFactor(0.75)

          Text("·")
            .font(.caption2.weight(.bold))
            .foregroundStyle(theme.mutedInk)
            .accessibilityHidden(true)

          Text(_activityTitle(state.activityType, isVi: isVi))
            .font(.system(.caption2, design: .rounded).weight(.semibold))
            .foregroundStyle(theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)

        Spacer(minLength: 6)

        _AetronLiveBrandBadge(theme: theme)
      }

      HStack(alignment: .lastTextBaseline, spacing: 14) {
        VStack(alignment: .leading, spacing: 2) {
          Text(isVi ? "Quãng đường" : "Distance")
            .font(.system(.caption2, design: .rounded).weight(.semibold))
            .foregroundStyle(theme.mutedInk)
            .lineLimit(1)

          HStack(alignment: .lastTextBaseline, spacing: 5) {
            Text(_distanceNumberOnly(state.distanceMeters, useMetric: metric))
              .font(.system(.largeTitle, design: .rounded).weight(.heavy).monospacedDigit())
              .foregroundStyle(theme.ink)
              .lineLimit(1)
              .minimumScaleFactor(0.65)

            Text(metric ? "km" : "mi")
              .font(.system(.footnote, design: .rounded).weight(.bold))
              .foregroundStyle(theme.brandAccent)
              .widgetAccentable()
              .lineLimit(1)
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
          "\(isVi ? "Quãng đường" : "Distance"): \(_distanceAccessibilityText(state.distanceMeters, useMetric: metric, isVi: isVi))"
        )

        Spacer(minLength: 8)

        VStack(alignment: .trailing, spacing: 4) {
          Text(_primaryRateHeading(isCycling: isCycling, isVi: isVi, average: true))
            .font(.system(.caption2, design: .rounded).weight(.semibold))
            .foregroundStyle(theme.mutedInk)
            .lineLimit(1)

          HStack(spacing: 5) {
            Image(systemName: isCycling ? "speedometer" : "bolt.fill")
              .font(.caption2.weight(.bold))
              .foregroundStyle(theme.brandAccent)
              .widgetAccentable()
              .accessibilityHidden(true)

            Text(
              isCycling
                ? _speedText(state.avgSpeedKmh, useMetric: metric)
                : _paceText(state.avgSpeedKmh, useMetric: metric)
            )
            .font(.system(.headline, design: .rounded).weight(.bold).monospacedDigit())
            .foregroundStyle(theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
          }
          .padding(.horizontal, 11)
          .padding(.vertical, 5)
          .background(
            theme.pillFill,
            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
          )
          .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
              .stroke(theme.borderColor, lineWidth: 0.8)
          )
        }
        .accessibilityElement(children: .combine)
      }

      HStack(spacing: 8) {
        _LockScreenDurationCard(
          title: isVi ? "Thời gian" : "Time",
          status: state.status,
          durationSeconds: state.durationSeconds,
          updatedAt: state.updatedAt,
          isLuminanceReduced: isLuminanceReduced,
          theme: theme
        )

        _LockScreenMetricCard(
          icon: modeInfo.symbol,
          title: isVi ? "Chế độ" : "Mode",
          value: modeInfo.title,
          accentColor: theme.brandAccent,
          theme: theme
        )

        _LockScreenMetricCard(
          icon: "flame.fill",
          title: isVi ? "Calo" : "Calories",
          value: _caloriesText(state),
          accentColor: theme.caloriesCoral,
          theme: theme
        )
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 14)
    .dynamicTypeSize(.xSmall ... .accessibility1)
    .modifier(_LockScreenChromeModifier(theme: theme))
  }
}

private struct _LiveDurationText: View {
  let status: String
  let durationSeconds: Int
  let updatedAt: Date
  let isLuminanceReduced: Bool
  let font: Font
  let color: Color

  var body: some View {
    Group {
      if _isSessionActivelyTicking(status, isLuminanceReduced: isLuminanceReduced),
         let anchor = _timerStartAnchor(updatedAt: updatedAt, durationSeconds: durationSeconds) {
        Text(timerInterval: anchor...Date.distantFuture, countsDown: false)
      } else {
        Text(_durationText(durationSeconds))
      }
    }
    .font(font.monospacedDigit())
    .foregroundStyle(color)
    .lineLimit(1)
    .minimumScaleFactor(0.7)
    .multilineTextAlignment(.leading)
  }
}

private struct _AetronLiveBrandBadge: View {
  let theme: _AetronTheme

  var body: some View {
    HStack(spacing: 5) {
      _AetronVectorMark(size: 16, color: theme.brandAccent)
        .widgetAccentable()

      VStack(alignment: .leading, spacing: 1.5) {
        HStack(spacing: 0) {
          Text("AE")
            .foregroundStyle(theme.brandAccent)
            .widgetAccentable()
          Text("TRON")
            .foregroundStyle(theme.ink)
        }
        .font(.caption2.weight(.black).italic())

        Capsule()
          .fill(
            LinearGradient(
              colors: [
                theme.brandAccent,
                theme.brandAccent.opacity(0.45),
                Color.clear
              ],
              startPoint: .leading,
              endPoint: .trailing
            )
          )
          .widgetAccentable()
          .frame(width: 40, height: 1.2)
      }
    }
    .padding(.horizontal, 9)
    .padding(.vertical, 4)
    .background(theme.cardFill, in: Capsule())
    .overlay(Capsule().stroke(theme.borderColor, lineWidth: 0.8))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Aetron")
  }
}

private struct _AetronVectorMark: View {
  let size: CGFloat
  let color: Color

  var body: some View {
    let height = size * (866.06742 / 1215.9102)
    _AetronBrandMarkShape()
      .fill(color, style: FillStyle(eoFill: true))
      .frame(width: size, height: height)
  }
}

private struct _AetronBrandMarkShape: Shape {
  func path(in rect: CGRect) -> Path {
    let minX: CGFloat = -52.87649
    let minY: CGFloat = 208.96629
    let markW: CGFloat = 1215.9102
    let markH: CGFloat = 866.06742

    let scale = min(rect.width / markW, rect.height / markH)
    let dx = (rect.width - markW * scale) / 2 - minX * scale + rect.minX
    let dy = (rect.height - markH * scale) / 2 - minY * scale + rect.minY

    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: x * scale + dx, y: y * scale + dy)
    }

    var path = Path()
    path.move(to: pt(697, 254))
    path.addLine(to: pt(804, 431))
    path.addLine(to: pt(408, 1030))
    path.addLine(to: pt(163, 1030))
    path.addLine(to: pt(264.15722, 883))
    path.addLine(to: pt(-7.84278, 883))
    path.addLine(to: pt(25.95103, 815))
    path.addLine(to: pt(310.95103, 815))
    path.addLine(to: pt(357.74485, 747))
    path.addLine(to: pt(161.74485, 747))
    path.addLine(to: pt(195.53866, 679))
    path.addLine(to: pt(404.53866, 679))
    path.addLine(to: pt(451.33247, 611))
    path.addLine(to: pt(187.33247, 611))
    path.addLine(to: pt(221.12629, 543))
    path.addLine(to: pt(498.12629, 543))
    path.closeSubpath()

    path.move(to: pt(820, 458))
    path.addLine(to: pt(1118, 1030))
    path.addLine(to: pt(885, 1030))
    path.addLine(to: pt(843, 946))
    path.addLine(to: pt(685, 946))
    path.addLine(to: pt(566, 832))
    path.addLine(to: pt(785, 832))
    path.addLine(to: pt(684, 638))
    path.closeSubpath()

    return path
  }
}

private struct _LockScreenCardShell<ValueContent: View>: View {
  let icon: String
  let title: String
  let accentColor: Color
  let theme: _AetronTheme
  @ViewBuilder let valueContent: () -> ValueContent

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 4) {
        Image(systemName: icon)
          .font(.caption2.weight(.bold))
          .foregroundStyle(accentColor)
          .widgetAccentable()
          .accessibilityHidden(true)

        Text(title)
          .font(.system(.caption2, design: .rounded).weight(.semibold))
          .foregroundStyle(theme.mutedInk)
          .lineLimit(1)
          .minimumScaleFactor(0.75)
      }

      valueContent()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 10)
    .padding(.vertical, 8)
    .background(
      theme.cardFill,
      in: RoundedRectangle(cornerRadius: 13, style: .continuous)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 13, style: .continuous)
        .stroke(theme.borderColor, lineWidth: 0.8)
    )
    .accessibilityElement(children: .combine)
  }
}

private struct _LockScreenDurationCard: View {
  let title: String
  let status: String
  let durationSeconds: Int
  let updatedAt: Date
  let isLuminanceReduced: Bool
  let theme: _AetronTheme

  var body: some View {
    _LockScreenCardShell(
      icon: "stopwatch.fill",
      title: title,
      accentColor: theme.brandAccent,
      theme: theme
    ) {
      _LiveDurationText(
        status: status,
        durationSeconds: durationSeconds,
        updatedAt: updatedAt,
        isLuminanceReduced: isLuminanceReduced,
        font: .system(.subheadline, design: .rounded).weight(.bold),
        color: theme.ink
      )
    }
  }
}

private struct _LockScreenMetricCard: View {
  let icon: String
  let title: String
  let value: String
  let accentColor: Color
  let theme: _AetronTheme

  var body: some View {
    _LockScreenCardShell(
      icon: icon,
      title: title,
      accentColor: accentColor,
      theme: theme
    ) {
      Text(value)
        .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
        .foregroundStyle(theme.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
  }
}

private struct _IslandCapsuleShell<ValueContent: View>: View {
  let icon: String
  let title: String
  let accentColor: Color
  let theme: _AetronTheme
  @ViewBuilder let valueContent: () -> ValueContent

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 3) {
        Image(systemName: icon)
          .font(.caption2.weight(.bold))
          .foregroundStyle(accentColor)
          .accessibilityHidden(true)
        Text(title)
          .font(.system(.caption2, design: .rounded).weight(.semibold))
          .foregroundStyle(theme.mutedInk)
          .lineLimit(1)
          .minimumScaleFactor(0.75)
      }
      valueContent()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 8)
    .padding(.vertical, 6)
    .background(
      theme.cardFill,
      in: RoundedRectangle(cornerRadius: 9, style: .continuous)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 9, style: .continuous)
        .stroke(theme.borderColor, lineWidth: 0.7)
    )
    .accessibilityElement(children: .combine)
  }
}

private struct _IslandDurationCapsule: View {
  let title: String
  let status: String
  let durationSeconds: Int
  let updatedAt: Date
  let theme: _AetronTheme

  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  var body: some View {
    _IslandCapsuleShell(
      icon: "timer",
      title: title,
      accentColor: theme.ink,
      theme: theme
    ) {
      _LiveDurationText(
        status: status,
        durationSeconds: durationSeconds,
        updatedAt: updatedAt,
        isLuminanceReduced: isLuminanceReduced,
        font: .system(.caption, design: .rounded).weight(.bold),
        color: theme.ink
      )
    }
  }
}

private struct _IslandMetricCapsule: View {
  let icon: String
  let title: String
  let value: String
  let accentColor: Color
  let theme: _AetronTheme

  var body: some View {
    _IslandCapsuleShell(
      icon: icon,
      title: title,
      accentColor: accentColor,
      theme: theme
    ) {
      Text(value)
        .font(.system(.caption, design: .rounded).weight(.bold).monospacedDigit())
        .foregroundStyle(theme.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
  }
}

private func _primaryRateHeading(isCycling: Bool, isVi: Bool, average: Bool) -> String {
  if isCycling {
    if average {
      return isVi ? "Tốc độ TB" : "Avg speed"
    }
    return isVi ? "Tốc độ" : "Speed"
  }
  if average {
    return isVi ? "Nhịp độ TB" : "Avg pace"
  }
  return isVi ? "Nhịp độ" : "Pace"
}

private func _normalizedStatus(_ status: String) -> String {
  status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
}

private func _isSessionActivelyTicking(_ status: String, isLuminanceReduced: Bool) -> Bool {
  if isLuminanceReduced {
    return false
  }
  let normalized = _normalizedStatus(status)
  return normalized != "paused" && normalized != "ended"
}

private func _timerStartAnchor(updatedAt: Date, durationSeconds: Int) -> Date? {
  guard updatedAt.timeIntervalSinceReferenceDate.isFinite else {
    return nil
  }
  let safeSeconds = TimeInterval(max(0, min(durationSeconds, _kMaxDurationSeconds)))
  let anchor = updatedAt.addingTimeInterval(-safeSeconds)
  guard anchor.timeIntervalSinceReferenceDate.isFinite,
        anchor >= Date.distantPast,
        anchor <= Date.distantFuture else {
    return nil
  }
  return anchor
}

private func _isVietnamese(_ code: String) -> Bool {
  code.lowercased().hasPrefix("vi")
}

private func _isCycling(_ activityType: String) -> Bool {
  let lower = activityType.lowercased()
  return lower == "cycling" || lower == "bike"
}

private func _activitySymbol(_ activityType: String) -> String {
  switch activityType.lowercased() {
  case "cycling", "bike":
    return "bicycle"
  case "walking", "walk":
    return "figure.walk"
  default:
    return "figure.run"
  }
}

private func _activityTitle(_ activityType: String, isVi: Bool) -> String {
  switch activityType.lowercased() {
  case "cycling", "bike":
    return isVi ? "Đạp xe" : "Cycling"
  case "walking", "walk":
    return isVi ? "Đi bộ" : "Walking"
  case "running", "run":
    return isVi ? "Chạy bộ" : "Running"
  default:
    return isVi ? "Tập luyện" : "Workout"
  }
}

private func _trackingModeDisplay(_ mode: String, isVi: Bool) -> (symbol: String, title: String) {
  switch mode.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
  case "outdoor", "gps":
    return ("location.fill", isVi ? "Ngoài trời" : "Outdoor")
  case "indoor", "treadmill", "step_fallback":
    return ("house.fill", isVi ? "Trong nhà" : "Indoor")
  case "auto":
    return ("dot.radiowaves.left.and.right", isVi ? "Tự động" : "Auto")
  default:
    return ("record.circle", isVi ? "Đang ghi" : "Tracking")
  }
}

private func _statusTitle(_ status: String, isVi: Bool) -> String {
  switch _normalizedStatus(status) {
  case "paused":
    return isVi ? "Tạm dừng" : "Paused"
  case "ended":
    return isVi ? "Hoàn thành" : "Finished"
  default:
    return isVi ? "Đang tập" : "Recording"
  }
}

private func _safeKilometers(_ meters: Double) -> Double {
  guard meters.isFinite, meters > 0 else {
    return 0
  }
  return meters / 1000.0
}

private func _durationText(_ seconds: Int) -> String {
  let clamped = max(0, min(seconds, _kMaxDurationSeconds))
  let hours = clamped / 3600
  let minutes = (clamped % 3600) / 60
  let remainingSeconds = clamped % 60
  if hours > 0 {
    return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
  }
  return String(format: "%02d:%02d", minutes, remainingSeconds)
}

private func _distanceNumberOnly(_ meters: Double, useMetric: Bool) -> String {
  let km = _safeKilometers(meters)
  let display = useMetric ? km : km / _kKmPerMile
  return String(format: "%.2f", display.isFinite ? display : 0)
}

private func _distanceText(_ meters: Double, useMetric: Bool) -> String {
  let km = _safeKilometers(meters)
  let display = useMetric ? km : km / _kKmPerMile
  return String(format: "%.2f %@", display.isFinite ? display : 0, useMetric ? "km" : "mi")
}

private func _distanceCompactText(_ meters: Double, useMetric: Bool) -> String {
  let km = _safeKilometers(meters)
  let display = useMetric ? km : km / _kKmPerMile
  return String(format: "%.1f %@", display.isFinite ? display : 0, useMetric ? "km" : "mi")
}

private func _distanceAccessibilityText(_ meters: Double, useMetric: Bool, isVi: Bool) -> String {
  let km = _safeKilometers(meters)
  let display = useMetric ? km : km / _kKmPerMile
  let safe = display.isFinite ? display : 0
  if useMetric {
    return String(format: "%.2f %@", safe, isVi ? "kilômét" : "kilometers")
  }
  return String(format: "%.2f %@", safe, isVi ? "dặm" : "miles")
}

private func _speedText(_ kmh: Double, useMetric: Bool) -> String {
  let safeKmh = kmh.isFinite && kmh > 0 ? kmh : 0
  let display = useMetric ? safeKmh : safeKmh / _kKmPerMile
  return String(format: "%.1f %@", display.isFinite ? display : 0, useMetric ? "km/h" : "mph")
}

private func _paceText(_ kmh: Double, useMetric: Bool) -> String {
  guard kmh.isFinite, kmh >= 0.1 else {
    return "—"
  }
  let effectiveSpeed = useMetric ? kmh : kmh / _kKmPerMile
  guard effectiveSpeed.isFinite, effectiveSpeed > 0 else {
    return "—"
  }
  let secondsPerUnit = 3600.0 / effectiveSpeed
  guard secondsPerUnit.isFinite else {
    return "—"
  }
  let rounded = secondsPerUnit.rounded()
  guard rounded.isFinite, rounded >= 0, rounded <= Double(Int.max) else {
    return "—"
  }
  let totalSeconds = Int(rounded)
  let minutes = totalSeconds / 60
  let seconds = totalSeconds % 60
  return String(format: "%d:%02d/%@", minutes, seconds, useMetric ? "km" : "mi")
}

private func _caloriesText(_ state: WorkoutLiveActivityAttributes.ContentState) -> String {
  guard state.caloriesAvailable == true else { return "--" }
  if state.caloriesLessThanOne == true { return "<1 kcal" }
  let prefix = state.caloriesPartial == true ? "~" : ""
  return "\(prefix)\(max(0, state.caloriesBurned)) kcal"
}
