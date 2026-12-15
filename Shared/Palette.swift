import SwiftUI

extension Grade {
    var color: Color {
        switch self {
        case .good: Color(red: 0.33, green: 0.86, blue: 0.98)
        case .fair: Color(red: 0.40, green: 0.91, blue: 0.72)
        case .moderate: Color(red: 0.97, green: 0.82, blue: 0.44)
        case .poor: Color(red: 1, green: 0.64, blue: 0.38)
        case .veryPoor: Color(red: 1, green: 0.50, blue: 0.56)
        case .severe: Color(red: 0.83, green: 0.62, blue: 1)
        }
    }
}

enum Palette {
    static let ink = Color(red: 0.055, green: 0.105, blue: 0.17)
    static let paper = Color(red: 0.94, green: 0.97, blue: 1)
    static let muted = Color(red: 0.66, green: 0.75, blue: 0.83)
    static let sky = Gradient(colors: [Color(red: 0.10, green: 0.20, blue: 0.30), ink])
}
