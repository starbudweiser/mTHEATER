import SwiftUI

/// Variante B — Grille d'affiches (Cards) avec tiroir fiche glissant.
struct PosterGridView: View {
    @ObservedObject var store: TheaterStore
    @State private var hoveredID: String?

    private var lang: AppLanguage { store.language }
    private var items: [TheaterItem] { store.displayedItems }

    private let columns = [
        GridItem(.adaptive(minimum: 185, maximum: 225), spacing: 14)
    ]

    var body: some View {
        ZStack(alignment: .trailing) {
            VStack(spacing: 0) {
                gridToolbar
                Divider().overlay(SandFlatTheme.border)
                gridContent
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(SandFlatTheme.windowBackground)

            if store.isGridDetailSheetOpen, let selected = store.selectedItem {
                Color.black.opacity(0.42)
                    .ignoresSafeArea()
                    .onTapGesture { store.closeGridDetail() }
                    .transition(.opacity)
                    .zIndex(10)

                slideDetailDrawer(for: selected)
                    .transition(.move(edge: .trailing))
                    .zIndex(15)
            }
        }
    }

    private var gridToolbar: some View {
        HStack(spacing: 8) {
            Text(L10n.bucketTitle(.thisWeek, lang))
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(SandFlatTheme.textPrimary)

            FlatTag(text: "\(lang.codeUpper) Strict", tone: .ok)
            FlatTag(text: "\(items.count)")

            Spacer()

            HStack(spacing: 6) {
                ForEach(lang.activePortalNames, id: \.self) { portal in
                    FlatTag(text: portal)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(SandFlatTheme.windowBackground)
    }

    @ViewBuilder
    private var gridContent: some View {
        if store.isLoading && items.isEmpty {
            VStack(spacing: 10) {
                ProgressView()
                Text(L10n.t("loading", lang))
                    .font(.system(size: 12))
                    .foregroundStyle(SandFlatTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if items.isEmpty {
            Text(L10n.t("empty.list", lang))
                .font(.system(size: 12.5))
                .foregroundStyle(SandFlatTheme.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(items) { item in
                        gridCard(item)
                    }
                }
                .padding(18)
            }
        }
    }

    private func gridCard(_ item: TheaterItem) -> some View {
        let isSelected = store.isGridDetailSheetOpen && store.selectedItem?.id == item.id
        let isHovered = hoveredID == item.id
        let bundle = item.bundle(for: lang)
        let trailersCount = bundle?.nativeTrailers.count ?? 0
        let isTrans = bundle?.isSynopsisTranslatedFromEnglish ?? false

        return Button {
            store.openGridDetail(for: item)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                PosterArtworkView(item: item, language: lang, width: nil, height: 252, compact: false)

                Text(bundle?.title ?? item.englishFallbackTitle)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(isSelected ? Color.white : SandFlatTheme.textPrimary)
                    .lineLimit(1)

                HStack {
                    Text(item.bestReleaseDateText(for: lang))
                        .font(.system(size: 11))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : SandFlatTheme.textSecondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if trailersCount > 0 {
                        FlatTag(text: "▶ \(trailersCount)", tone: isSelected ? .onSelection : .accent)
                    } else {
                        FlatTag(text: "0 vid.", tone: isSelected ? .onSelection : .neutral)
                    }
                }

                HStack(spacing: 4) {
                    FlatTag(text: bundle?.sourcePortal ?? "TMDb", tone: isSelected ? .onSelection : .neutral)
                    if isTrans {
                        FlatTag(text: L10n.t("badge.trad.short", lang), tone: isSelected ? .onSelection : .warn)
                    }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                cardBackground(selected: isSelected, hovered: isHovered),
                in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                    .strokeBorder(isSelected ? Color.clear : SandFlatTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { over in hoveredID = over ? item.id : nil }
    }

    private func cardBackground(selected: Bool, hovered: Bool) -> Color {
        if selected { return SandFlatTheme.accent }
        if hovered { return SandFlatTheme.rowHover }
        return SandFlatTheme.panelSurface
    }

    private func slideDetailDrawer(for item: TheaterItem) -> some View {
        let bundle = item.bundle(for: lang)
        return VStack(spacing: 0) {
            HStack {
                Text(bundle?.title ?? item.englishFallbackTitle)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(SandFlatTheme.textPrimary)
                    .lineLimit(1)
                Spacer()
                Button {
                    store.closeGridDetail()
                } label: {
                    Label(L10n.t("close", lang), systemImage: "xmark")
                }
                .buttonStyle(FlatMatButtonStyle(variant: .secondary, compact: true))
                .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(SandFlatTheme.windowBackground)

            Divider().overlay(SandFlatTheme.border)

            DetailView(store: store, item: item)
        }
        .frame(width: 650)
        .frame(maxHeight: .infinity)
        .background(SandFlatTheme.windowBackground)
        .overlay(alignment: .leading) {
            Rectangle().fill(SandFlatTheme.border).frame(width: 1)
        }
        .shadow(color: .black.opacity(0.28), radius: 24, x: -8, y: 0)
    }
}
