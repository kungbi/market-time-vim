import SwiftUI

// Snapshot of the user's dracula.nvim overrides. An app extension must not
// depend on access to a terminal configuration or a third-party font.
enum Dracula {
    private static func rgb(_ value: UInt32) -> Color {
        Color(.sRGB,
              red: Double(value >> 16 & 255) / 255,
              green: Double(value >> 8 & 255) / 255,
              blue: Double(value & 255) / 255, opacity: 1)
    }

    static let background = rgb(0x22212C)
    static let foreground = rgb(0xF8F8F2)
    static let selection  = rgb(0x454158)
    static let comment    = rgb(0x7970A9)
    static let red        = rgb(0xFF9580)
    static let orange     = rgb(0xFFCA80)
    static let yellow     = rgb(0xFFFF80)
    static let green      = rgb(0x8AFF80)
    static let purple     = rgb(0x9580FF)
    static let cyan       = rgb(0x80FFEA)
    static let pink       = rgb(0xFF80BF)
    static let lavender   = rgb(0xAA99FF)
    static let black      = rgb(0x191A21)
    static let surface    = rgb(0x302E40)
    static let muted      = rgb(0xB4ACD0)

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}
