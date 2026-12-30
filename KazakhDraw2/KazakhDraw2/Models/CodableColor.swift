import Foundation
import SwiftUI
import UIKit

/// Platform-independent RGBA color wrapper for clean Codable storage.
public struct CodableColor: Codable, Equatable, Hashable {
    public var r: Double
    public var g: Double
    public var b: Double
    public var a: Double

    public init(r: Double, g: Double, b: Double, a: Double = 1.0) {
        self.r = max(0, min(1, r))
        self.g = max(0, min(1, g))
        self.b = max(0, min(1, b))
        self.a = max(0, min(1, a))
    }

    public init(hex: String, alpha: Double = 1.0) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var intVal: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&intVal)
        let r, g, b, a: Double
        switch cleaned.count {
        case 6:
            r = Double((intVal >> 16) & 0xFF) / 255.0
            g = Double((intVal >> 8) & 0xFF) / 255.0
            b = Double(intVal & 0xFF) / 255.0
            a = alpha
        case 8:
            r = Double((intVal >> 24) & 0xFF) / 255.0
            g = Double((intVal >> 16) & 0xFF) / 255.0
            b = Double((intVal >> 8) & 0xFF) / 255.0
            a = Double(intVal & 0xFF) / 255.0
        default:
            r = 0; g = 0; b = 0; a = alpha
        }
        self.init(r: r, g: g, b: b, a: a)
    }

    public init(_ color: Color) {
        let ui = UIColor(color)
        var rr: CGFloat = 0
        var gg: CGFloat = 0
        var bb: CGFloat = 0
        var aa: CGFloat = 1
        if ui.getRed(&rr, green: &gg, blue: &bb, alpha: &aa) {
            self.init(r: Double(rr), g: Double(gg), b: Double(bb), a: Double(aa))
        } else {
            var white: CGFloat = 0
            ui.getWhite(&white, alpha: &aa)
            self.init(r: Double(white), g: Double(white), b: Double(white), a: Double(aa))
        }
    }

    public var color: Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    public var uiColor: UIColor {
        UIColor(red: r, green: g, blue: b, alpha: a)
    }

    public var cgColor: CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    public func withAlpha(_ alpha: Double) -> CodableColor {
        CodableColor(r: r, g: g, b: b, a: alpha)
    }

    public var hexString: String {
        let ri = Int((r * 255.0).rounded())
        let gi = Int((g * 255.0).rounded())
        let bi = Int((b * 255.0).rounded())
        return String(format: "#%02X%02X%02X", ri, gi, bi)
    }

    public static func lerp(_ lhs: CodableColor, _ rhs: CodableColor, t: Double) -> CodableColor {
        let k = max(0, min(1, t))
        return CodableColor(
            r: lhs.r + (rhs.r - lhs.r) * k,
            g: lhs.g + (rhs.g - lhs.g) * k,
            b: lhs.b + (rhs.b - lhs.b) * k,
            a: lhs.a + (rhs.a - lhs.a) * k
        )
    }

    // Convenience presets
    public static let black = CodableColor(hex: "#000000")
    public static let white = CodableColor(hex: "#FFFFFF")
    public static let clear = CodableColor(r: 0, g: 0, b: 0, a: 0)
    public static let kazakhSky = CodableColor(hex: "#00AFCA")
    public static let kazakhGold = CodableColor(hex: "#FEC50C")
    public static let coral = CodableColor(hex: "#FF5A5F")
    public static let emerald = CodableColor(hex: "#2ECC71")
    public static let cobalt = CodableColor(hex: "#2F80ED")
    public static let slate = CodableColor(hex: "#334155")
}

/// Codable 2D point helper.
public struct Vec2: Codable, Equatable, Hashable {
    public var x: Double
    public var y: Double

    public init(_ x: Double = 0, _ y: Double = 0) {
        self.x = x
        self.y = y
    }

    public var cgPoint: CGPoint { CGPoint(x: x, y: y) }
    public init(_ pt: CGPoint) { self.init(Double(pt.x), Double(pt.y)) }

    public static func + (l: Vec2, r: Vec2) -> Vec2 { Vec2(l.x + r.x, l.y + r.y) }
    public static func - (l: Vec2, r: Vec2) -> Vec2 { Vec2(l.x - r.x, l.y - r.y) }
    public static func * (l: Vec2, s: Double) -> Vec2 { Vec2(l.x * s, l.y * s) }
    public static func / (l: Vec2, s: Double) -> Vec2 { abs(s) < 1e-8 ? .zero : Vec2(l.x / s, l.y / s) }
    public static let zero = Vec2(0, 0)

    public var length: Double { hypot(x, y) }
    public func distance(to other: Vec2) -> Double { hypot(x - other.x, y - other.y) }
    public func normalized() -> Vec2 {
        let len = length
        return len < 1e-8 ? Vec2(0, 0) : Vec2(x / len, y / len)
    }
    public func rotated(by radians: Double) -> Vec2 {
        let c = cos(radians), s = sin(radians)
        return Vec2(x * c - y * s, x * s + y * c)
    }
    public static func lerp(_ a: Vec2, _ b: Vec2, t: Double) -> Vec2 {
        Vec2(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
    }
}
