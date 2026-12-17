import SwiftUI
import AppKit

// The palette is lifted from the instrument itself: a brass bezel, a cool
// optical-glass field, and a ground that is almost but not quite neutral.
// Every colour is a dynamic NSColor, so the app tracks the system appearance
// without a single `if colorScheme == .dark` anywhere in the view code.

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green:   CGFloat((hex >>  8) & 0xFF) / 255,
                  blue:    CGFloat( hex        & 0xFF) / 255,
                  alpha:   1)
    }

    static func pair(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let base = NSColor(hex: isDark ? dark : light)
            return alpha < 1 ? base.withAlphaComponent(alpha) : base
        }
    }
}

enum Ink {
    static let ground    = Color(nsColor: .pair(0xDFE4E1, 0x070A09))
    static let ground2   = Color(nsColor: .pair(0xCFD7D3, 0x0C1211))
    static let field     = Color(nsColor: .pair(0xF7F9F7, 0x121918))
    static let fieldHi   = Color(nsColor: .pair(0xFFFFFF, 0x1C2523))
    static let fieldEdge = Color(nsColor: .pair(0xDFE5E2, 0x090E0D))
    static let ink       = Color(nsColor: .pair(0x141A18, 0xE9EEEB))
    static let inkSoft   = Color(nsColor: .pair(0x495451, 0x9BA9A4))
    static let inkFaint  = Color(nsColor: .pair(0x8A9793, 0x5B6A65))
    static let brass     = Color(nsColor: .pair(0x8A6524, 0xCBA162))
    static let glass     = Color(nsColor: .pair(0x3B6A61, 0x7BADA2))
    static let rule      = Color(nsColor: .pair(0x141A18, 0xE9EEEB, alpha: 0.14))
    static let ruleSoft  = Color(nsColor: .pair(0x141A18, 0xE9EEEB, alpha: 0.07))
    static let panel     = Color(nsColor: .pair(0xF3F6F4, 0x0D1312))
    static let hover     = Color(nsColor: .pair(0x141A18, 0xE9EEEB, alpha: 0.075))
    static let hoverHard = Color(nsColor: .pair(0x141A18, 0xE9EEEB, alpha: 0.17))

    static let hazeColor = NSColor.pair(0xFFF1D8, 0xD9AE66)
    static func hazeStrength(_ scheme: ColorScheme) -> Double { scheme == .dark ? 0.42 : 0.30 }
}

// New York (the system serif) for the one thing you are meant to read;
// SF Mono for the instrument chrome. No network, no bundled font files.
enum Face {
    static func serif(_ size: CGFloat, _ weight: Font.Weight = .light) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

extension View {
    /// Small uppercase tracked label, the engraved-instrument voice.
    func engraved(_ size: CGFloat = 9, tracking: CGFloat = 2.6) -> some View {
        self.font(Face.mono(size))
            .textCase(.uppercase)
            .tracking(tracking)
    }
}
