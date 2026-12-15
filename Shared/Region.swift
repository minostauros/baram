import AppIntents
import Foundation
import CoreLocation

enum Region: String, AppEnum, Codable, Sendable {
    case seoul, busan, daegu, incheon, gwangju, daejeon, ulsan, sejong
    case suwon, chuncheon, cheongju, hongseong, jeonju, muan, andong, changwon, jeju

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "지역")
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .seoul: "서울", .busan: "부산", .daegu: "대구", .incheon: "인천",
        .gwangju: "광주", .daejeon: "대전", .ulsan: "울산", .sejong: "세종",
        .suwon: "수원", .chuncheon: "춘천", .cheongju: "청주", .hongseong: "홍성",
        .jeonju: "전주", .muan: "무안", .andong: "안동", .changwon: "창원", .jeju: "제주"
    ]

    var name: String {
        Self.caseDisplayRepresentations[self].map { String(localized: $0.title) } ?? rawValue
    }

    var coordinates: (latitude: Double, longitude: Double) {
        switch self {
        case .seoul: (37.5665, 126.9780)
        case .busan: (35.1796, 129.0756)
        case .daegu: (35.8714, 128.6014)
        case .incheon: (37.4563, 126.7052)
        case .gwangju: (35.1595, 126.8526)
        case .daejeon: (36.3504, 127.3845)
        case .ulsan: (35.5384, 129.3114)
        case .sejong: (36.4800, 127.2890)
        case .suwon: (37.2636, 127.0286)
        case .chuncheon: (37.8813, 127.7298)
        case .cheongju: (36.6424, 127.4890)
        case .hongseong: (36.6013, 126.6608)
        case .jeonju: (35.8242, 127.1480)
        case .muan: (34.9905, 126.4817)
        case .andong: (36.5684, 128.7294)
        case .changwon: (35.2280, 128.6811)
        case .jeju: (33.4996, 126.5312)
        }
    }
}

extension Region {
    static func closest(to location: CLLocation) -> Region {
        let position = (latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        return Self.allCases.min { distance($0.coordinates, from: position) < distance($1.coordinates, from: position) } ?? .seoul
    }

    static func distance(_ point: (latitude: Double, longitude: Double),
                         from origin: (latitude: Double, longitude: Double)) -> Double {
        CLLocation(latitude: point.latitude, longitude: point.longitude)
            .distance(from: CLLocation(latitude: origin.latitude, longitude: origin.longitude))
    }
}
