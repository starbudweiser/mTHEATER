import SwiftUI

struct PosterArtworkView: View {
    let item: TheaterItem
    let language: AppLanguage
    let width: CGFloat?
    let height: CGFloat
    var compact: Bool = false

    private var bundle: LocalizedMediaBundle? {
        item.bundle(for: language)
    }

    private var gradientColors: [Color] {
        let hexes = item.accentPairHex
        let c1 = Color(hex: hexes.first ?? "#7D4349")
        let c2 = Color(hex: hexes.last ?? "#231416")
        return [c1, c2]
    }

    var body: some View {
        ZStack {
            if let posterURL = bundle?.nativePosterURL {
                AsyncImage(url: posterURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    case .failure:
                        fallbackPoster
                    case .empty:
                        fallbackPoster
                    @unknown default:
                        fallbackPoster
                    }
                }
            } else {
                missingNativePoster
            }

            if !compact && bundle?.nativePosterURL != nil {
                VStack {
                    HStack {
                        Text(item.kind == .movie ? L10n.t("filter.movies", language) : L10n.t("filter.series", language))
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(SandFlatTheme.accent, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        Spacer()
                        Text(language.codeUpper)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                    Spacer()
                }
                .padding(6)
            }
        }
        .frame(minWidth: width == nil ? 0 : width, maxWidth: width ?? .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                .strokeBorder(SandFlatTheme.border, lineWidth: 1)
        )
    }

    private var fallbackPoster: some View {
        ZStack {
            LinearGradient(colors: gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            if compact {
                Image(systemName: item.kind == .movie ? "film" : "tv")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.88))
            } else {
                VStack(alignment: .leading) {
                    Spacer()
                    Text(bundle?.title ?? item.englishFallbackTitle)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var missingNativePoster: some View {
        ZStack {
            SandFlatTheme.subSurface
            if compact {
                Image(systemName: item.kind == .movie ? "film" : "tv")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(SandFlatTheme.textSecondary)
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "photo")
                        .font(.system(size: 18))
                        .foregroundStyle(SandFlatTheme.textMuted)
                    Text(L10n.t("no.native.poster", language))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(SandFlatTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }
            }
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
