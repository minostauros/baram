import Darwin
import Foundation

enum Particle: String, CaseIterable, Identifiable {
    case coarse = "PM10"
    case fine = "PM2.5"

    var id: Self { self }
    var name: String { self == .fine ? "초미세먼지" : "미세먼지" }
    var thresholds: [Double] {
        self == .fine ? [15, 25, 37.5, 50, 75] : [45, 50, 75, 100, 150]
    }

    func grade(for value: Double) -> Grade {
        let index = thresholds.firstIndex { value <= $0 } ?? thresholds.count
        return Grade.allCases[index]
    }
}

enum Grade: String, CaseIterable, Identifiable {
    case good = "좋음"
    case fair = "양호"
    case moderate = "보통"
    case poor = "나쁨"
    case veryPoor = "매우 나쁨"
    case severe = "심각"

    var id: Self { self }
}

struct AirReading: Codable, Sendable {
    let end: Date
    let fine: Double?
    let coarse: Double?

    subscript(particle: Particle) -> Double? {
        particle == .fine ? fine : coarse
    }

    var expiry: Date { end.addingTimeInterval(4 * 3600) }

    var koreaTime: String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "ko_KR"))
        style.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .gmt
        return end.formatted(style)
    }

    static let sample = AirReading(end: .now, fine: 19.2, coarse: 37.4)
}

struct AirQualityClient {
    enum LoadError: Error {
        case invalidURL, invalidResponse, incompleteReading
    }

    private struct Response: Decodable {
        struct Current: Decodable {
            let time: TimeInterval
            let pm2_5: Double?
            let pm10: Double?

            func reading(at date: Date) throws -> AirReading {
                func concentration(_ value: Double?) -> Double? {
                    guard let value, value.isFinite, value >= 0 else { return nil }
                    return (value * 10).rounded() / 10
                }

                let end = Date(timeIntervalSince1970: time)
                let fine = concentration(pm2_5)
                let coarse = concentration(pm10)
                guard end <= date, end.addingTimeInterval(4 * 3600) > date,
                      fine != nil || coarse != nil else { throw LoadError.incompleteReading }
                return AirReading(end: end, fine: fine, coarse: coarse)
            }
        }

        let current: Current
    }

    func fetch(_ region: Region) async throws -> AirReading {
        let coordinates = region.coordinates
        var components = URLComponents()
        components.scheme = "https"
        components.host = "air-quality-api.open-meteo.com"
        components.path = "/v1/air-quality"
        components.queryItems = [
            .init(name: "latitude", value: String(coordinates.latitude)),
            .init(name: "longitude", value: String(coordinates.longitude)),
            .init(name: "current", value: "pm2_5,pm10"),
            .init(name: "domains", value: "cams_global"),
            .init(name: "timeformat", value: "unixtime"),
            .init(name: "timezone", value: "GMT")
        ]
        guard let url = components.url else { throw LoadError.invalidURL }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw LoadError.invalidResponse
        }
        let reading = try JSONDecoder().decode(Response.self, from: data).current.reading(at: .now)
        if let snapshot = try? JSONEncoder().encode(reading) {
            UserDefaults.standard.set(snapshot, forKey: cacheKey(for: region))
        }
        return reading
    }

    func cached(_ region: Region, at date: Date = .now) -> AirReading? {
        guard let data = UserDefaults.standard.data(forKey: cacheKey(for: region)),
              let reading = try? JSONDecoder().decode(AirReading.self, from: data),
              reading.expiry > date else { return nil }
        return reading
    }

    private func cacheKey(for region: Region) -> String { "reading-v1-\(region.rawValue)" }
}

enum AirTarget: Equatable, Sendable {
    case model(Region)
    case station(String, fallback: Region)

    var name: String {
        switch self {
        case .model(let region): region.name
        case .station(let name, _): name
        }
    }

    var fallbackRegion: Region {
        switch self {
        case .model(let region), .station(_, let region): region
        }
    }
}

struct AirDisplay: Sendable {
    let target: AirTarget
    let reading: AirReading?
    var cached = false

    var source: String {
        switch target {
        case .model: "모델 추정"
        case .station: "측정소 실측"
        }
    }

    var isStation: Bool {
        if case .station = target { return true }
        return false
    }
}

struct AirPreferences: Codable, Equatable {
    private static let group = "group.kr.baram.air"
    var apiKey = ""
    var stationName: String?
    var automaticRegion: Region?

    private static func file(createDirectory: Bool = false) throws -> URL {
        let manager = FileManager.default
        if let localFolder = Bundle.main.object(forInfoDictionaryKey: "BaramLocalSettingsFolder") as? String,
           let user = getpwuid(getuid()) {
            let home = URL(fileURLWithPath: String(cString: user.pointee.pw_dir), isDirectory: true)
            let folder = home.appendingPathComponent("Library/Application Support", isDirectory: true)
                .appendingPathComponent(localFolder, isDirectory: true)
            if createDirectory {
                try manager.createDirectory(at: folder, withIntermediateDirectories: true,
                                            attributes: [.posixPermissions: 0o700])
            }
            return folder.appendingPathComponent("air-preferences.json")
        }
        guard let folder = manager.containerURL(forSecurityApplicationGroupIdentifier: group) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return folder.appendingPathComponent("air-preferences.json")
    }

    static func load() -> AirPreferences {
        guard let file = try? file(), let data = try? Data(contentsOf: file),
              let saved = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return saved
    }

    func save() throws {
        let file = try Self.file(createDirectory: true)
        let temporary = file.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: temporary) }
        guard FileManager.default.createFile(atPath: temporary.path, contents: try JSONEncoder().encode(self),
                                             attributes: [.posixPermissions: 0o600]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        if FileManager.default.fileExists(atPath: file.path) {
            _ = try FileManager.default.replaceItemAt(file, withItemAt: temporary, options: .usingNewMetadataOnly)
        } else {
            try FileManager.default.moveItem(at: temporary, to: file)
        }
    }

    func target(fallback region: Region) -> AirTarget {
        let fallback = automaticRegion ?? region
        if !apiKey.isEmpty, let stationName {
            return .station(stationName, fallback: fallback)
        }
        return .model(fallback)
    }
}

extension AirQualityClient {
    func display(_ target: AirTarget, apiKey: String) async -> AirDisplay {
        if case .station(let station, _) = target {
            let key = "station-reading-v1-\(station)"
            if let reading = try? await AirKoreaClient(apiKey: apiKey).fetch(station) {
                if !Task.isCancelled, let data = try? JSONEncoder().encode(reading) {
                    UserDefaults.standard.set(data, forKey: key)
                }
                return AirDisplay(target: target, reading: reading)
            }
            let reading = UserDefaults.standard.data(forKey: key)
                .flatMap { try? JSONDecoder().decode(AirReading.self, from: $0) }
            if let reading, reading.expiry > .now {
                return AirDisplay(target: target, reading: reading, cached: true)
            }
            return AirDisplay(target: target, reading: nil)
        }
        let region = target.fallbackRegion
        if let reading = try? await fetch(region) {
            return AirDisplay(target: target, reading: reading)
        }
        return AirDisplay(target: target, reading: cached(region), cached: true)
    }
}

struct AirKoreaClient {
    let apiKey: String

    enum Failure: Error {
        case request, authentication, noData
    }

    private struct Envelope<Item: Decodable>: Decodable {
        struct Response: Decodable {
            struct Header: Decodable { let resultCode: String }
            struct Body: Decodable {
                let items: [Item]?
                let totalCount: Int?
            }
            let header: Header
            let body: Body?
        }
        let response: Response
    }

    private struct Observation: Decodable {
        let dataTime: String
        let pm10Value: String?
        let pm25Value: String?
        let pm10Flag: String?
        let pm25Flag: String?

        func reading(at now: Date, formatter: DateFormatter) -> AirReading? {
            func concentration(_ value: String?, flag: String?) -> Double? {
                guard flag?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false,
                      let value, let number = Double(value), number.isFinite, number >= 0 else { return nil }
                return number
            }

            let midnight = dataTime.hasSuffix(" 24:00")
            let time = midnight ? String(dataTime.dropLast(5)) + "00:00" : dataTime
            guard let timestamp = formatter.date(from: time) else { return nil }
            let end = midnight ? timestamp.addingTimeInterval(86400) : timestamp
            let fine = concentration(pm25Value, flag: pm25Flag)
            let coarse = concentration(pm10Value, flag: pm10Flag)
            let reading = AirReading(end: end, fine: fine, coarse: coarse)
            guard end <= now, reading.expiry > now, fine != nil || coarse != nil else { return nil }
            return reading
        }
    }

    static func normalizedKey(_ input: String) -> String {
        let key = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return key.removingPercentEncoding ?? key
    }

    func fetch(_ station: String) async throws -> AirReading {
        let result = try await request("ArpltnInforInqireSvc/getMsrstnAcctoRltmMesureDnsty",
                                       parameters: ["stationName": station, "dataTerm": "DAILY",
                                                    "numOfRows": "6", "ver": "1.5"],
                                       item: Observation.self)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let now = Date.now
        let readings = (result.items ?? []).compactMap { $0.reading(at: now, formatter: formatter) }
        guard let latest = readings.max(by: { $0.end < $1.end }) else { throw Failure.noData }
        return latest
    }

    private func request<T: Decodable>(_ path: String, parameters: [String: String],
                                       item: T.Type) async throws -> Envelope<T>.Response.Body {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "apis.data.go.kr"
        components.path = "/B552584/\(path)"
        components.queryItems = parameters.map { URLQueryItem(name: $0.key, value: $0.value) }
            + [URLQueryItem(name: "returnType", value: "json"), URLQueryItem(name: "serviceKey", value: apiKey)]
        // Some servers decode + in query values as a space.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard !apiKey.isEmpty, let url = components.url else { throw Failure.authentication }
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: URLRequest(url: url, timeoutInterval: 12))
        guard let http = response as? HTTPURLResponse else { throw Failure.request }
        if [400, 401, 403].contains(http.statusCode) { throw Failure.authentication }
        guard (200..<300).contains(http.statusCode) else { throw Failure.request }
        guard let envelope = try? JSONDecoder().decode(Envelope<T>.self, from: data) else {
            throw Failure.request
        }
        guard envelope.response.header.resultCode == "00", let body = envelope.response.body else {
            throw Failure.authentication
        }
        return body
    }
}
