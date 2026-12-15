import CoreLocation
import SwiftUI
import WidgetKit

@main
struct BaramApp: App {
    var body: some Scene {
        Window("바람", id: "air") {
            Dashboard()
        }
        .defaultSize(width: 548, height: 395)
        .windowResizability(.contentSize)
    }
}

struct Dashboard: View {
    @AppStorage("selected-region") private var selectedRegion = Region.seoul
    @State private var display: AirDisplay?
    @State private var preferences = AirPreferences.load()
    @State private var loading = false
    @State private var refresh = 0
    @State private var showScale = false
    @State private var showSettings = false
    @State private var settingsError = false

    private let client = AirQualityClient()
    private var target: AirTarget { preferences.target(fallback: selectedRegion) }
    private var visibleReading: AirReading? {
        guard display?.target == target, let reading = display?.reading, reading.expiry > .now else { return nil }
        return reading
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            header
            HStack(spacing: 12) {
                ForEach(Particle.allCases) { particle in
                    readingCard(particle)
                }
            }
            status
            Divider().overlay(.white.opacity(0.10))
            HStack {
                Label("알림 센터 → 위젯 편집 → 바람", systemImage: "rectangle.3.group")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Button("등급 기준") { showScale.toggle() }
                    .popover(isPresented: $showScale, arrowEdge: .bottom) { ScaleGuide() }
            }
            .foregroundStyle(Palette.muted)
        }
        .padding(28)
        .frame(width: 548, height: 395)
        .foregroundStyle(Palette.paper)
        .background {
            LinearGradient(gradient: Palette.sky, startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
        .task(id: LoadID(target: target, refresh: refresh)) {
            let target = target
            let key = preferences.apiKey
            while !Task.isCancelled {
                await load(target, apiKey: key)
                try? await Task.sleep(for: .seconds(3600))
            }
        }
        .sheet(isPresented: $showSettings) {
            AirSettingsView(preferences: preferences, fallback: selectedRegion) { next in
                try save(next)
            }
        }
        .alert("설정을 저장할 수 없습니다.", isPresented: $settingsError) {
            Button("확인", role: .cancel) {}
        }
        .onOpenURL { url in
            guard url.host == "region", let region = Region(rawValue: url.lastPathComponent) else { return }
            selectedRegion = region
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "wind")
                .font(.system(size: 25, weight: .medium))
                .foregroundStyle(Grade.good.color)
                .frame(width: 48, height: 48)
                .background(Grade.good.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("바람").font(.system(size: 27, weight: .bold))
                Text("현재 미세먼지 · \(target.name)")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
            }
            Spacer()
            Picker("지역", selection: Binding(get: { selectedRegion }, set: selectRegion)) {
                ForEach(Region.allCases, id: \.self) { region in
                    Text(region.name).tag(region)
                }
            }
            .labelsHidden()
            .frame(width: 94)
            Button {
                refresh += 1
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .accessibilityLabel("새로고침")
            .help("새로고침")
            .disabled(loading)
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
            }
            .accessibilityLabel("대기질 설정")
            .help("대기질 설정")
            .keyboardShortcut(",", modifiers: .command)
        }
    }

    private func readingCard(_ particle: Particle) -> some View {
        let value = visibleReading?[particle]
        let grade = value.map(particle.grade)
        let tint = grade?.color ?? Palette.muted
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(particle.name).font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(particle.rawValue)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Palette.muted)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value.map { $0.formatted(.number.precision(.fractionLength(0...1))) } ?? "–")
                    .font(.system(size: 45, weight: .semibold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("µg/m³").font(.system(size: 12)).foregroundStyle(Palette.muted)
            }
            Label(grade?.rawValue ?? "자료 없음", systemImage: "circle.fill")
                .font(.system(size: 12, weight: .semibold))
                .padding(.vertical, 5)
                .padding(.horizontal, 8)
                .foregroundStyle(tint)
                .background(tint.opacity(0.12), in: Capsule())
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 15))
        .overlay {
            RoundedRectangle(cornerRadius: 15).strokeBorder(tint.opacity(0.23))
        }
        .accessibilityElement(children: .combine)
    }

    private var status: some View {
        HStack(spacing: 8) {
            if loading {
                ProgressView().controlSize(.small).scaleEffect(0.75)
            }
            if let reading = visibleReading {
                Text("\(reading.koreaTime) KST · \(display?.source ?? "")\(display?.cached == true ? " · 저장값" : "")")
            } else {
                Text(loading ? "대기질을 불러오는 중…" : "대기질을 불러올 수 없습니다.")
            }
            Spacer()
            if case .station = target {
                Link("에어코리아", destination: URL(string: "https://www.airkorea.or.kr")!)
                    .foregroundStyle(Grade.good.color)
            } else {
                Link("Open-Meteo · CAMS", destination: URL(string: "https://open-meteo.com/en/docs/air-quality-api")!)
                    .foregroundStyle(Grade.good.color)
            }
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Palette.muted)
        .frame(height: 18)
    }

    private func load(_ target: AirTarget, apiKey: String) async {
        loading = true
        let result = await client.display(target, apiKey: apiKey)
        guard !Task.isCancelled else { return }
        display = result
        loading = false
    }

    private func save(_ value: AirPreferences) throws {
        try value.save()
        preferences = value
        refresh += 1
        WidgetCenter.shared.reloadTimelines(ofKind: "kr.baram.air.quality")
    }

    private func selectRegion(_ region: Region) {
        if preferences.automaticRegion != nil || !preferences.apiKey.isEmpty {
            var next = preferences
            next.automaticRegion = nil
            if !next.apiKey.isEmpty {
                next.stationName = Station.closest(to: region.coordinates)?.name
            }
            do { try save(next) }
            catch { settingsError = true; return }
        }
        selectedRegion = region
    }

    private struct LoadID: Equatable {
        var target: AirTarget
        var refresh: Int
    }
}

struct ScaleGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("미세먼지 등급").font(.headline)
            Text("현재 표시된 농도를 WHO 2021년 24시간 권고치와 중간 목표치에 대입한 앱 표시용 등급입니다.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .leading, horizontalSpacing: 17, verticalSpacing: 9) {
                GridRow {
                    Text("상태")
                    ForEach(Particle.allCases) { particle in
                        Text(particle.rawValue)
                    }
                }.font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(Array(Grade.allCases.enumerated()), id: \.element) { index, grade in
                    GridRow {
                        Label(grade.rawValue, systemImage: "circle.fill").foregroundStyle(grade.color)
                        ForEach(Particle.allCases) { particle in
                            Text(bound(for: particle, at: index))
                        }
                    }
                    .font(.system(size: 12).monospacedDigit())
                }
            }
            Text("단위 µg/m³").font(.caption).foregroundStyle(.secondary)
            Link("WHO 대기질 가이드라인", destination: URL(string: "https://www.who.int/publications/b/59593")!)
                .font(.caption)
        }
        .padding(20)
        .frame(width: 324)
    }

    private func bound(for particle: Particle, at index: Int) -> String {
        let bounds = particle.thresholds
        if index == 0 { return "≤ \(bounds[0].formatted())" }
        if index == bounds.count { return "> \(bounds[index - 1].formatted())" }
        return "\(bounds[index - 1].formatted()) 초과–\(bounds[index].formatted())"
    }
}

struct Station: Decodable, Identifiable {
    let name: String
    let address: String
    let latitude: Double
    let longitude: Double

    var id: String { "\(name)|\(latitude)|\(longitude)" }

    static let catalog: [Station] = {
        guard let url = Bundle.main.url(forResource: "Stations", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let records = try? JSONDecoder().decode([Station].self, from: data) else { return [] }
        return records.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }()

    static func closest(to origin: (latitude: Double, longitude: Double)) -> Station? {
        catalog.map { station in
            (station, Region.distance((station.latitude, station.longitude), from: origin))
        }.min { $0.1 < $1.1 }?.0
    }
}

struct AirSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey: String
    @State private var stationName: String?
    @State private var automaticRegion: Region?
    @State private var search = ""
    @State private var issue: String?
    @State private var saving = false
    @StateObject private var location = LocationLookup()
    let fallback: Region
    let onSave: (AirPreferences) throws -> Void

    init(preferences: AirPreferences, fallback: Region, onSave: @escaping (AirPreferences) throws -> Void) {
        _apiKey = State(initialValue: preferences.apiKey)
        _stationName = State(initialValue: preferences.stationName)
        _automaticRegion = State(initialValue: preferences.automaticRegion)
        self.fallback = fallback
        self.onSave = onSave
    }

    private var normalizedKey: String { AirKoreaClient.normalizedKey(apiKey) }
    private var filteredStations: [Station] {
        guard !search.isEmpty else { return Station.catalog }
        return Station.catalog.filter { $0.name.localizedCaseInsensitiveContains(search)
            || $0.address.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("대기질 설정").font(.title2.bold())
            VStack(alignment: .leading, spacing: 5) {
                SecureField("에어코리아 서비스 키", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                Text("키가 비어 있으면 Open-Meteo의 대기질 추정치를 표시합니다.")
                    .font(.caption).foregroundStyle(.secondary)
                Link("공공데이터포털에서 키 발급", destination: URL(string: "https://www.data.go.kr/data/15073861/openapi.do")!)
                    .font(.caption)
            }
            Divider()
            HStack {
                Button("현재 위치 사용", systemImage: "location") {
                    issue = nil
                    location.request()
                }
                .disabled(location.loading)
                if location.loading { ProgressView().controlSize(.small) }
                Spacer()
                if let automaticRegion {
                    Text(automaticRegion.name).foregroundStyle(.secondary)
                    Button("위치 선택 해제") { self.automaticRegion = nil }
                }
            }
            Text("선택한 경우에만 macOS 위치 권한을 요청합니다. 가까운 곳은 Mac에서 계산하고 실제 좌표는 저장하거나 전송하지 않습니다.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !normalizedKey.isEmpty {
                TextField("측정소 이름 또는 주소 검색", text: $search)
                    .textFieldStyle(.roundedBorder)
                List(filteredStations) { station in
                    Button {
                        stationName = station.name
                        automaticRegion = nil
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(station.name)
                                Text(station.address).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if station.name == stationName { Image(systemName: "checkmark") }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .frame(height: 165)
                Text("선택한 측정소 · \(stationName ?? "저장할 때 \(fallback.name)에서 가까운 곳을 선택합니다")")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let issue = issue ?? location.issue {
                Text(issue).font(.caption).foregroundStyle(.orange)
            }
            HStack {
                Spacer()
                Button("취소", role: .cancel) { dismiss() }
                Button(saving ? "확인 중…" : "저장") { Task { await save() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(saving || location.loading)
            }
        }
        .padding(24)
        .frame(width: 470)
        .onReceive(location.$resolved) { nearest in
            guard let nearest else { return }
            automaticRegion = nearest.region
            stationName = nearest.station?.name
        }
    }

    private func save() async {
        saving = true
        issue = nil
        defer { saving = false }
        let defaultRegion = automaticRegion ?? fallback
        let selected = normalizedKey.isEmpty ? nil : (stationName ?? Station.closest(to: defaultRegion.coordinates)?.name)
        if !normalizedKey.isEmpty {
            do {
                _ = try await AirKoreaClient(apiKey: normalizedKey).fetch("종로구")
            } catch AirKoreaClient.Failure.noData {
                // The API authenticated the request, but a reading is temporarily unavailable.
            } catch {
                issue = "에어코리아 키를 확인할 수 없습니다. 대기오염정보 활용 승인과 네트워크 연결을 확인해 주세요."
                return
            }
        }
        do {
            try onSave(AirPreferences(apiKey: normalizedKey, stationName: selected, automaticRegion: automaticRegion))
            dismiss()
        } catch {
            issue = "공유 설정을 저장할 수 없습니다. 바람의 공유 데이터 접근 권한을 확인해 주세요."
        }
    }
}

final class LocationLookup: NSObject, ObservableObject, CLLocationManagerDelegate {
    struct Selection {
        let region: Region
        let station: Station?
    }

    @Published private(set) var loading = false
    @Published private(set) var issue: String?
    @Published private(set) var resolved: Selection?
    private lazy var manager: CLLocationManager = {
        let manager = CLLocationManager()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        return manager
    }()
    private var timeout: Task<Void, Never>?

    func request() {
        issue = nil
        resolved = nil
        loading = true
        timeout?.cancel()
        timeout = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(25))
            guard !Task.isCancelled, let self, self.loading else { return }
            self.finish("현재 위치를 확인하지 못했습니다. 측정소나 지역을 직접 선택할 수 있습니다.")
        }
        startIfAllowed()
    }

    private func startIfAllowed() {
        switch manager.authorizationStatus {
        case .notDetermined, .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            finish("위치 접근이 꺼져 있습니다. 측정소나 지역을 직접 선택할 수 있습니다.")
        @unknown default:
            finish("현재 위치를 사용할 수 없습니다.")
        }
    }

    private func finish(_ message: String? = nil) {
        timeout?.cancel()
        manager.stopUpdatingLocation()
        loading = false
        issue = message
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard loading, manager.authorizationStatus != .notDetermined else { return }
        startIfAllowed()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard loading, let current = locations.last else { return }
        let coordinates = (latitude: current.coordinate.latitude, longitude: current.coordinate.longitude)
        resolved = Selection(region: Region.closest(to: current), station: Station.closest(to: coordinates))
        finish()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard loading else { return }
        finish("현재 위치를 확인하지 못했습니다. 측정소나 지역을 직접 선택할 수 있습니다.")
    }
}
