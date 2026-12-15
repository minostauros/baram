import AppIntents
import SwiftUI
import WidgetKit

struct AirConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "미세먼지"
    static let description = IntentDescription("표시할 지역을 선택합니다.")

    @Parameter(title: "지역", default: .seoul)
    var region: Region

    @Parameter(title: "앱에서 선택한 위치 또는 측정소 사용", default: true)
    var followApp: Bool
}

struct AirEntry: TimelineEntry {
    let date: Date
    let display: AirDisplay
    var preview = false

    var reading: AirReading? { display.reading }
}

struct AirProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> AirEntry {
        example(.seoul)
    }

    func snapshot(for configuration: AirConfiguration, in context: Context) async -> AirEntry {
        if context.isPreview { return example(configuration.region) }
        return await current(configuration)
    }

    func timeline(for configuration: AirConfiguration, in context: Context) async -> Timeline<AirEntry> {
        let entry = await current(configuration)
        let minutes: Double = entry.reading == nil || entry.display.cached ? 20 : 60
        var entries = [entry]
        if let reading = entry.reading, reading.expiry > entry.date {
            entries.append(AirEntry(date: reading.expiry, display: AirDisplay(target: entry.display.target, reading: nil)))
        }
        return Timeline(entries: entries, policy: .after(entry.date.addingTimeInterval(minutes * 60)))
    }

    private func example(_ region: Region) -> AirEntry {
        AirEntry(date: .now, display: AirDisplay(target: .model(region), reading: .sample), preview: true)
    }

    private func current(_ configuration: AirConfiguration) async -> AirEntry {
        let preferences = configuration.followApp ? AirPreferences.load() : AirPreferences()
        let target = preferences.target(fallback: configuration.region)
        let display = await AirQualityClient().display(target, apiKey: preferences.apiKey)
        return AirEntry(date: .now, display: display)
    }
}

struct AirWidgetView: View {
    let entry: AirEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    private var compact: Bool { family == .systemSmall }
    private var primary: Color { renderingMode == .fullColor ? Palette.paper : .primary }
    private var secondary: Color { renderingMode == .fullColor ? Palette.muted : .secondary }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 8) {
            HStack(spacing: 4) {
                Image(systemName: "location.fill").font(.system(size: 9))
                Text(entry.display.target.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                if !compact { Text("WHO 권고치 참고").font(.system(size: 10)).foregroundStyle(secondary) }
            }
            Spacer(minLength: 0)
            if compact {
                VStack(spacing: 6) {
                    ForEach(Particle.allCases) { particle in
                        row(particle)
                    }
                }
            } else {
                HStack(spacing: 8) {
                    ForEach(Particle.allCases) { particle in
                        tile(particle)
                    }
                }
            }
            Spacer(minLength: 0)
            Text(footer)
                .font(.system(size: compact ? 9 : 10, weight: .medium))
                .foregroundStyle(secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(primary)
        .containerBackground(for: .widget) {
            LinearGradient(gradient: Palette.sky, startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .widgetURL(URL(string: "baram-air://region/\(entry.display.target.fallbackRegion.rawValue)"))
    }

    private var footer: String {
        if entry.preview { return compact ? "WHO 참고 · 예시" : "모델 추정 · 예시" }
        let source = entry.display.source
        guard let reading = entry.reading else { return "\(source) · 자료 없음" }
        if compact { return entry.display.cached ? "\(source) · 저장값" : source }
        return "\(source) · \(reading.koreaTime) KST\(entry.display.cached ? " · 저장값" : "")"
    }

    private func tint(_ grade: Grade?) -> Color {
        renderingMode == .fullColor ? (grade?.color ?? Palette.muted) : .primary
    }

    private func row(_ particle: Particle) -> some View {
        let value = entry.reading?[particle]
        let grade = value.map(particle.grade)
        return HStack(spacing: 5) {
            Circle().fill(tint(grade)).frame(width: 5, height: 5)
            VStack(alignment: .leading, spacing: 2) {
                Text(particle.name).foregroundStyle(secondary).font(.system(size: 9))
                Text(grade?.rawValue ?? "자료 없음")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint(grade))
                    .lineLimit(1)
                    .minimumScaleFactor(0.77)
            }
            Spacer(minLength: 1)
            VStack(alignment: .trailing, spacing: 0) {
                Text(value.map { $0.formatted(.number.precision(.fractionLength(0...1))) } ?? "–")
                    .font(.system(size: 19, weight: .semibold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text("µg/m³").font(.system(size: 7)).foregroundStyle(secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(particle.name) \(grade?.rawValue ?? "자료 없음")")
        .accessibilityValue(value.map { "\($0) 마이크로그램 매 세제곱미터" } ?? "")
    }

    private func tile(_ particle: Particle) -> some View {
        let value = entry.reading?[particle]
        let grade = value.map(particle.grade)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(particle.name).font(.system(size: 10, weight: .medium))
                Spacer(minLength: 2)
                Text(particle.rawValue).font(.system(size: 9, weight: .medium))
            }
            .foregroundStyle(secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value.map { $0.formatted(.number.precision(.fractionLength(0...1))) } ?? "–")
                    .font(.system(size: 26, weight: .semibold, design: .rounded).monospacedDigit())
                Text("µg/m³").font(.system(size: 9)).foregroundStyle(secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Label(grade?.rawValue ?? "자료 없음", systemImage: "circle.fill")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(tint(grade))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((renderingMode == .fullColor ? Color.white : Color.primary).opacity(0.07), in: RoundedRectangle(cornerRadius: 11))
        .accessibilityElement(children: .combine)
    }
}

@main
struct BaramWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "kr.baram.air.quality", intent: AirConfiguration.self, provider: AirProvider()) {
            AirWidgetView(entry: $0)
        }
        .configurationDisplayName("미세먼지")
        .description("선택한 지역의 미세먼지와 초미세먼지를 WHO 권고치를 참고한 색과 상태명으로 확인합니다.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
