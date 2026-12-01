import AppKit
import SwiftUI

/// Thème "Flat Mat" arrondis 8 px — Clair Sable (`#F4F1EC`) / Sombre (`#131316`) & Accent Velours Pastel.
enum SandFlatTheme {
    private static func dynNS(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255,
                alpha: 1.0
            )
        }
    }

    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: dynNS(light, dark))
    }

    // Couleurs de Socle (30/11/2026) : clair sable, sombre neutre sans teinte brune.
    static let bgNS             = dynNS(0xECE3D0, 0x131316)
    static let windowBackground = Color(nsColor: bgNS)
    /// Barre du haut et colonne de navigation : surface claire du sable ; le sombre garde le fond.
    static let chrome           = dyn(0xF7F1E3, 0x131316)
    static let panelNS          = dynNS(0xF7F1E3, 0x232327)
    static let panelSurface     = Color(nsColor: panelNS)
    static let subSurface       = dyn(0xE1D6BD, 0x2C2C31)
    static let inputSurface     = dyn(0xE1D6BD, 0x1C1C1F)
    static let rowAlternate     = dyn(0xF2EADA, 0x1C1C1F)
    static let rowHover         = dyn(0xE6DBC0, 0x2C2C31)

    static let borderNS         = dynNS(0xD6C9AB, 0x303035)
    static let border           = Color(nsColor: borderNS)
    static let borderSubtle     = dyn(0xE3D9C1, 0x28282D)

    static let textPrimaryNS    = dynNS(0x2B2619, 0xF5F5F7)
    static let textPrimary      = Color(nsColor: textPrimaryNS)
    static let textSecondaryNS  = dynNS(0x5C533D, 0x98989F)
    static let textSecondary    = Color(nsColor: textSecondaryNS)
    static let textMuted        = dyn(0x6E644D, 0x85858C)

    // Accent validé : Velours Pastel (non flashy, mat)
    /// Lettre « m » du nom : couleur de la marque.
    static let brandNS          = dynNS(0x9C5358, 0xAD6368)
    static let brand            = Color(nsColor: brandNS)
    /// Accent : bleu Socle sur le sable (règle « Clair sable »), inchangé en sombre.
    static let accentNS         = dynNS(0x0369A1, 0xAD6368)
    static let accent           = Color(nsColor: accentNS)
    static let onAccent         = Color.white
    static let accentSoft       = dyn(0xE1D6BD, 0x2D2022)

    static let success          = dyn(0x276038, 0x4AA86D)
    static let warning          = dyn(0x764B06, 0xCC9845)
    static let danger           = dyn(0x9E2C1B, 0xC7665E)

    static let cornerRadius: CGFloat = 8
}

enum AppThemeMode: String, CaseIterable, Identifiable, Sendable {
    case light
    case dark
    var id: String { rawValue }

    var nsAppearance: NSAppearance? {
        switch self {
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

struct BrandWordmark: View {
    var size: CGFloat = 15

    var body: some View {
        (Text("m").foregroundStyle(SandFlatTheme.brand) + Text("THEATER").foregroundStyle(SandFlatTheme.textPrimary))
            .font(.system(size: size, weight: .bold))
    }
}

struct FlatMatCard<Content: View>: View {
    var title: String?
    var background: Color = SandFlatTheme.panelSurface
    var padding: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title.uppercased())
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(SandFlatTheme.textMuted)
            }
            content()
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                .strokeBorder(SandFlatTheme.border, lineWidth: 1)
        )
    }
}

struct FlatTag: View {
    enum Tone {
        case neutral
        case accent
        case ok
        case warn
        case danger
        case onSelection
    }

    let text: String
    var tone: Tone = .neutral

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .foregroundStyle(fgColor)
            .background(bgColor, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
    }

    private var fgColor: Color {
        switch tone {
        case .neutral: return SandFlatTheme.textSecondary
        case .accent: return SandFlatTheme.accent
        case .ok: return SandFlatTheme.success
        case .warn: return SandFlatTheme.warning
        case .danger: return SandFlatTheme.danger
        case .onSelection: return .white
        }
    }

    private var bgColor: Color {
        switch tone {
        case .neutral: return SandFlatTheme.subSurface
        case .accent: return SandFlatTheme.accentSoft
        case .ok: return SandFlatTheme.success.opacity(0.16)
        case .warn: return SandFlatTheme.warning.opacity(0.18)
        case .danger: return SandFlatTheme.danger.opacity(0.16)
        case .onSelection: return Color.white.opacity(0.20)
        }
    }

    private var borderColor: Color {
        switch tone {
        case .neutral: return SandFlatTheme.borderSubtle
        default: return .clear
        }
    }
}

struct FlatMatButtonStyle: ButtonStyle {
    enum Variant {
        case secondary
        case accent
    }

    var variant: Variant = .secondary
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 11 : 12, weight: .semibold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, compact ? 9 : 12)
            .padding(.vertical, compact ? 5 : 7)
            .foregroundStyle(variant == .accent ? Color.white : SandFlatTheme.textPrimary)
            .background(
                bg(pressed: configuration.isPressed),
                in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                    .strokeBorder(variant == .accent ? Color.clear : SandFlatTheme.border, lineWidth: 1)
            )
    }

    private func bg(pressed: Bool) -> Color {
        switch variant {
        case .accent:
            return pressed ? SandFlatTheme.accent.opacity(0.85) : SandFlatTheme.accent
        case .secondary:
            return pressed ? SandFlatTheme.rowHover : SandFlatTheme.subSurface
        }
    }
}
