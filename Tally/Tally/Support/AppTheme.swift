import SwiftUI
import UIKit

enum AppTheme {
    static let bg = Color(hex: "#F7F3EF")
    static let backgroundTop = Color(hex: "#FBF7F2")
    static let backgroundBottom = Color(hex: "#F7F3EF")
    static let surface = Color.white.opacity(0.94)
    static let surfaceWarm = Color(hex: "#FFFDFC")
    static let surfaceTint = Color(hex: "#F3E4DE")
    static let divider = Color.black.opacity(0.06)
    static let dividerStrong = Color.black.opacity(0.1)
    static let textPrimary = Color(hex: "#15191D")
    static let textSecondary = Color(hex: "#7A838D")
    static let textTertiary = Color(hex: "#A1A8B0")
    static let textPlaceholder = Color(hex: "#A9B0B7")
    static let accent = Color(hex: "#7FC8AE")
    static let accentDeep = Color(hex: "#1F2733")
    static let accentSoft = Color(hex: "#E7C6C1")
    static let accentGlow = Color(hex: "#CFE8DD")
    static let positive = Color(hex: "#247A55")
    static let success = positive
    static let warning = Color(hex: "#F2E2B8")
    static let danger = Color(hex: "#C44D4D")
    static let dark = Color(hex: "#111820")
    static let mint = Color(hex: "#CFECE1")
    static let teal = Color(hex: "#CDE9E6")
    static let peach = Color(hex: "#F2D2CF")
    static let blueGray = Color(hex: "#DDE7EF")
    static let yellow = Color(hex: "#F2E2B8")
    static let lavender = Color(hex: "#E9E4F5")
    static let brandSage = accent
    static let brandInk = accentDeep
    static let accentPink = accentSoft
    static let shellTopGlow = Color(hex: "#F3E4DE")
    static let shellTopGlowStrong = Color(hex: "#EED7CC")
    static let shellTrailingGlow = Color(hex: "#CFE8DD")
    static let shellCenterGlow = Color(hex: "#EEF3EA")
    static let shellBottomGlow = Color(hex: "#E8EEE8")
    static let shellBottomGlowWarm = Color(hex: "#F4EADF")
    static let shellBackdrop = Color.white.opacity(0.52)
    static let glassFill = Color.white.opacity(0.72)
    static let glassFillStrong = Color.white.opacity(0.78)
    static let glassStroke = Color.white.opacity(0.72)
    static let glassLine = Color.white.opacity(0.8)
    static let glassHighlight = Color.white.opacity(0.9)
    static let glassLowlight = Color.black.opacity(0.08)
    static let shadow = Color.black.opacity(0.08)
    static let shadowStrong = Color.black.opacity(0.16)
    static let glassShadow = Color.black.opacity(0.12)
    static let glassNavShadow = Color(hex: "#111827").opacity(0.12)
    static let buttonPrimaryShadow = Color(hex: "#111820").opacity(0.24)
    static let fabHalo = Color(hex: "#E6F1EB")
}

struct AppBackgroundView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    AppTheme.backgroundTop,
                    Color(hex: "#F3EEE6"),
                    Color(hex: "#DCEBDF").opacity(0.34),
                    AppTheme.backgroundBottom
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Ellipse()
                .fill(AppTheme.shellTopGlowStrong.opacity(0.32))
                .frame(width: 430, height: 360)
                .blur(radius: 76)
                .offset(x: -96, y: -292)

            Ellipse()
                .fill(AppTheme.shellCenterGlow.opacity(0.34))
                .frame(width: 320, height: 268)
                .blur(radius: 72)
                .offset(x: 16, y: -24)

            Circle()
                .fill(AppTheme.shellTrailingGlow.opacity(0.56))
                .frame(width: 438, height: 438)
                .blur(radius: 88)
                .offset(x: 158, y: 166)

            Circle()
                .fill(AppTheme.shellBottomGlow.opacity(0.42))
                .frame(width: 360, height: 360)
                .blur(radius: 82)
                .offset(x: -98, y: 354)

            Ellipse()
                .fill(AppTheme.shellBottomGlowWarm.opacity(0.26))
                .frame(width: 320, height: 232)
                .blur(radius: 74)
                .offset(x: 116, y: 398)

            LinearGradient(
                colors: [Color.white.opacity(0.26), Color.white.opacity(0.08), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .blendMode(.softLight)

            Rectangle()
                .fill(Color.white.opacity(0.1))
                .blur(radius: 118)
                .blendMode(.screen)
        }
        .ignoresSafeArea()
    }
}

extension Color {
    init(hex: String) {
        let sanitized = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&int)
        let a, r, g, b: UInt64

        switch sanitized.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
