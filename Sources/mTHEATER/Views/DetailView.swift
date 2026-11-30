import SwiftUI

struct DetailView: View {
    @ObservedObject var store: TheaterStore
    let item: TheaterItem

    @State private var hoveredCastID: String?
    @State private var hoveredTrailerID: String?

    private var lang: AppLanguage { store.language }
    private var bundle: LocalizedMediaBundle? { item.bundle(for: lang) }
    private var trailers: [TrailerItem] { bundle?.nativeTrailers ?? [] }
    private var isSaved: Bool { store.watchlistIDs.contains(item.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                heroSection
                synopsisCard
                trailersSection
                castSection
                photosAndReleasesSection
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SandFlatTheme.windowBackground)
    }

    private var heroSection: some View {
        HStack(alignment: .top, spacing: 16) {
            PosterArtworkView(item: item, language: lang, width: 112, height: 162, compact: false)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    FlatTag(text: bundle?.sourcePortal ?? "TMDb", tone: .accent)
                    let isTrans = bundle?.isSynopsisTranslatedFromEnglish ?? false
                    FlatTag(
                        text: L10n.t(isTrans ? "badge.translated" : "badge.native", lang),
                        tone: isTrans ? .warn : .ok
                    )
                    FlatTag(text: item.bestReleaseDateText(for: lang))
                    FlatTag(text: item.runtimeText)
                    if store.isEnrichingDetail {
                        ProgressView()
                            .controlSize(.small)
                    }
                }

                Text(bundle?.title ?? item.englishFallbackTitle)
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(SandFlatTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if let genres = bundle?.genres, !genres.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(genres.prefix(4), id: \.self) { genre in
                            FlatTag(text: genre)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .clipped()
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        if !trailers.isEmpty {
                            Button {
                                store.openVideoPlayer(trailerIndex: 0)
                            } label: {
                                Label("\(L10n.t("watch.trailer", lang)) (\(lang.codeUpper))", systemImage: "play.fill")
                            }
                            .buttonStyle(FlatMatButtonStyle(variant: .accent))
                        }

                        Button {
                            store.toggleWatchlist(for: item)
                        } label: {
                            Label(
                                L10n.t(isSaved ? "watchlist.added" : "watchlist.add", lang),
                                systemImage: isSaved ? "bookmark.fill" : "bookmark"
                            )
                        }
                        .buttonStyle(FlatMatButtonStyle(variant: .secondary))

                        if let portalURL = bundle?.portalDetailURL {
                            Link(destination: portalURL) {
                                Label(L10n.t("open.portal", lang), systemImage: "arrow.up.right.square")
                            }
                            .buttonStyle(FlatMatButtonStyle(variant: .secondary))
                        }
                    }

                    if trailers.isEmpty {
                        Text(L10n.t("no.native.trailer", lang))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(SandFlatTheme.danger)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(SandFlatTheme.danger.opacity(0.14), in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
                    }
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var synopsisCard: some View {
        let isTrans = bundle?.isSynopsisTranslatedFromEnglish ?? false
        let title = isTrans
            ? "\(L10n.t("synopsis", lang)) · \(L10n.t("badge.translated", lang))"
            : L10n.t("synopsis", lang)
        let syn = (bundle?.synopsis ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        return FlatMatCard(title: title) {
            Text(syn.isEmpty ? L10n.t("no.synopsis", lang) : syn)
                .font(.system(size: 13))
                .lineSpacing(3)
                .foregroundStyle(syn.isEmpty ? SandFlatTheme.textSecondary : SandFlatTheme.textPrimary)
                .textSelection(.enabled)
        }
    }

    private var trailersSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.t("trailers", lang).uppercased())
                .font(.system(size: 10.5, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(SandFlatTheme.textMuted)

            if trailers.isEmpty {
                FlatMatCard {
                    Text(L10n.t("no.native.trailer", lang))
                        .font(.system(size: 12))
                        .foregroundStyle(SandFlatTheme.textSecondary)
                }
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(Array(trailers.enumerated()), id: \.element.id) { idx, trailer in
                        Button {
                            store.openVideoPlayer(trailerIndex: idx)
                        } label: {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                        .fill(SandFlatTheme.accent)
                                        .frame(width: 32, height: 32)
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(trailer.title)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(SandFlatTheme.textPrimary)
                                        .lineLimit(1)
                                    Text("\(trailer.sourceName) · \(trailer.duration) · \(lang.codeUpper)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(SandFlatTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(10)
                            .background(
                                hoveredTrailerID == trailer.id ? SandFlatTheme.rowHover : SandFlatTheme.panelSurface,
                                in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                    .strokeBorder(SandFlatTheme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .onHover { over in hoveredTrailerID = over ? trailer.id : nil }
                    }
                }
            }
        }
    }

    private var castSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.t("cast", lang).uppercased())
                .font(.system(size: 10.5, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(SandFlatTheme.textMuted)

            if item.cast.isEmpty {
                FlatMatCard {
                    Text(store.isEnrichingDetail ? L10n.t("loading", lang) : "—")
                        .font(.system(size: 12))
                        .foregroundStyle(SandFlatTheme.textSecondary)
                }
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(item.cast) { member in
                        Button {
                            store.openPerson(member)
                        } label: {
                            HStack(spacing: 9) {
                                CastAvatarView(member: member, size: 34)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(member.name)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(SandFlatTheme.textPrimary)
                                        .lineLimit(1)
                                    Text(member.role)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(SandFlatTheme.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                hoveredCastID == member.id ? SandFlatTheme.rowHover : SandFlatTheme.panelSurface,
                                in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                    .strokeBorder(SandFlatTheme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .onHover { over in hoveredCastID = over ? member.id : nil }
                    }
                }
            }
        }
    }

    private var photosAndReleasesSection: some View {
        HStack(alignment: .top, spacing: 10) {
            FlatMatCard(title: L10n.t("photos", lang)) {
                let photos = bundle?.nativePhotoURLs ?? []
                if photos.isEmpty {
                    Text(L10n.t("no.native.photos", lang))
                        .font(.system(size: 11.5))
                        .foregroundStyle(SandFlatTheme.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 74, alignment: .center)
                } else {
                    HStack(spacing: 8) {
                        ForEach(photos.prefix(4), id: \.self) { url in
                            AsyncImage(url: url) { phase in
                                switch phase {
                                case .success(let image):
                                    image.resizable().aspectRatio(contentMode: .fill)
                                default:
                                    SandFlatTheme.subSurface
                                }
                            }
                            .frame(minWidth: 0, maxWidth: .infinity)
                            .frame(height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                    .strokeBorder(SandFlatTheme.border, lineWidth: 1)
                            )
                        }
                    }
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity)

            FlatMatCard(title: L10n.t("releases", lang)) {
                VStack(spacing: 4) {
                    ForEach(item.releases) { rel in
                        HStack(spacing: 6) {
                            Text(rel.countryCode)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(SandFlatTheme.textPrimary)
                            Spacer(minLength: 4)
                            Text("\(rel.dateText) · \(rel.portalName)")
                                .font(.system(size: 11.5))
                                .foregroundStyle(SandFlatTheme.textSecondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 3)
                        if rel.id != item.releases.last?.id {
                            Divider().overlay(SandFlatTheme.borderSubtle)
                        }
                    }
                }
            }
            .frame(minWidth: 210, maxWidth: 250)
        }
    }
}

struct CastAvatarView: View {
    let member: CastMember
    let size: CGFloat

    var body: some View {
        Group {
            if let url = member.profileImageURL {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().aspectRatio(contentMode: .fill)
                    default:
                        initialsView
                    }
                }
            } else {
                initialsView
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
    }

    private var initialsView: some View {
        let initials = member.name
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map(String.init)
            .joined()
        return ZStack {
            SandFlatTheme.subSurface
            Text(initials.isEmpty ? "?" : initials)
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(SandFlatTheme.textPrimary)
        }
    }
}
