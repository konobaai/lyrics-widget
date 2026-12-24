import SwiftUI
import UIKit

/// The look of the Live Activity, the Dynamic Island and the widgets.
nonisolated enum Theme: String, Codable, CaseIterable, Identifiable {
    case liquidGlass, midnight, sunset, forest, album

    var id: Self { self }

    var name: String {
        switch self {
        case .liquidGlass: "Liquid Glass"
        case .midnight: "Midnight"
        case .sunset: "Sunset"
        case .forest: "Forest"
        case .album: "Album Color"
        }
    }

    struct Palette {
        /// Dark enough for white text, also at half strength for the next line.
        let top: Color
        let bottom: Color
        /// Light enough to read on the Dynamic Island, which is always black.
        let accent: Color
    }

    /// nil for Liquid Glass, which has no colors of its own.
    func palette(album: Int?) -> Palette? {
        switch self {
        case .liquidGlass: nil
        case .midnight: Palette(top: Color(hex: 0x27305E), bottom: Color(hex: 0x0D1026), accent: Color(hex: 0xB9C4FF))
        case .sunset: Palette(top: Color(hex: 0x8A3A2C), bottom: Color(hex: 0x3B1537), accent: Color(hex: 0xFFC2A1))
        case .forest: Palette(top: Color(hex: 0x1F5440), bottom: Color(hex: 0x0B211C), accent: Color(hex: 0xA9E5C3))
        case .album: Self.palette(from: album ?? 0x0B7A75)
        }
    }

    /// Keeps the cover's hue but fixes the brightness, so lyrics stay readable on any cover.
    private static func palette(from album: Int) -> Palette {
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0
        UIColor(Color(hex: album)).getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: nil)
        let color = { (s: CGFloat, b: CGFloat) in Color(hue: hue, saturation: saturation * s, brightness: b) }
        return Palette(top: color(1, min(brightness, 0.42)), bottom: color(1, min(brightness, 0.42) * 0.4),
                       accent: color(0.4, 1))
    }
}

nonisolated extension Color {
    init(hex: Int) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension Theme.Palette {
    var gradient: LinearGradient { LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom) }
}
