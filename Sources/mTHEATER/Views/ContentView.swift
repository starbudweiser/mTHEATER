import SwiftUI

struct ContentView: View {
    @ObservedObject var store: TheaterStore
    @State private var hoveredNav: SidebarSection?
    @State private var hoveredRowID: String?

    private var lang: AppLanguage { store.language }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                titleBar
                    .zIndex(1)
                Divider().overlay(SandFlatTheme.border)
                mainBody
            }
            .ignoresSafeArea(.container, edges: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(SandFlatTheme.windowBackground)

            // Lecteur vidéo interne glissant recouvrant toute la zone sous la barre de fenêtre
            if store.isVideoOverlayOpen, let item = store.selectedItem {
                SlidingVideoOverlay(store: store, item: item)
                    .transition(.move(edge: .trailing))
                    .zIndex(30)
            }

            // Modale Fiche Personne
            if let person = store.activePersonDetails {
                PersonSheetOverlay(store: store, person: person)
                    .zIndex(40)
            }
        }
        .frame(minWidth: 1120, maxWidth: .infinity, minHeight: 680, maxHeight: .infinity)
    }

    // MARK: - Barre supérieure unifiée (conforme à la maquette)

    private var titleBar: some View {
        HStack(spacing: 10) {
            BrandWordmark(size: 15)
                .fixedSize()

            if store.isVideoOverlayOpen {
                Spacer(minLength: 6)
            } else {
                Rectangle()
                    .fill(SandFlatTheme.border)
                    .frame(width: 1, height: 18)

                // Recherche
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(SandFlatTheme.textSecondary)
                    TextField(L10n.t("search.placeholder", lang), text: $store.searchQuery)
                        .textFieldStyle(.plain)
                        .focusEffectDisabled()
                        .font(.system(size: 12))
                        .onSubmit { store.triggerSearch() }
                    if store.isSearchingRemote {
                        ProgressView().controlSize(.mini)
                    } else if !store.searchQuery.isEmpty {
                        Button {
                            store.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(SandFlatTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .frame(minWidth: 140, maxWidth: 225)
                .background(SandFlatTheme.inputSurface, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                        .strokeBorder(SandFlatTheme.border, lineWidth: 1)
                )

                // Filtre Tous / Films / Séries
                segmentedKindFilter
                    .fixedSize()

                Spacer(minLength: 6)

                // Bascule intégrée Vue A (Calendrier) <-> Vue Grille (B)
                layoutSwitcher
                    .fixedSize()

                // Badge portails actifs (+ indicateur discret de chargement)
                HStack(spacing: 5) {
                    if store.isLoading {
                        ProgressView().controlSize(.mini)
                    }
                    Text(lang.activePortalsSummary)
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                }
                .fixedSize()
                .padding(.horizontal, 9)
                .frame(height: 28)
                .foregroundStyle(SandFlatTheme.accent)
                .background(SandFlatTheme.accentSoft, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))

                // Sélecteur de langue FR / EN / IT / ES
                languageSwitcher
                    .fixedSize()

                // Bascule Clair Sable / Sombre
                Button {
                    store.themeMode = (store.themeMode == .light) ? .dark : .light
                } label: {
                    Image(systemName: store.themeMode == .light ? "moon" : "sun.max")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .foregroundStyle(SandFlatTheme.textPrimary)
                .background(SandFlatTheme.subSurface, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                        .strokeBorder(SandFlatTheme.border, lineWidth: 1)
                )
                .fixedSize()
            }
        }
        .padding(.leading, 88)
        .padding(.trailing, 14)
        .frame(height: 52)
        .frame(maxWidth: .infinity)
        .background(SandFlatTheme.chrome)
    }

    private var segmentedKindFilter: some View {
        HStack(spacing: 2) {
            ForEach(MediaKindFilter.allCases) { kind in
                let active = store.kindFilter == kind
                let label: String = {
                    switch kind {
                    case .all: return L10n.t("filter.all", lang)
                    case .movie: return L10n.t("filter.movies", lang)
                    case .series: return L10n.t("filter.series", lang)
                    }
                }()
                Button {
                    store.kindFilter = kind
                } label: {
                    Text(label)
                        .font(.system(size: 11.5, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .foregroundStyle(active ? Color.white : SandFlatTheme.textSecondary)
                        .background(
                            active ? SandFlatTheme.accent : Color.clear,
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(SandFlatTheme.subSurface, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                .strokeBorder(SandFlatTheme.border, lineWidth: 1)
        )
    }

    private var layoutSwitcher: some View {
        HStack(spacing: 2) {
            layoutBtn(.calendarSplit, label: L10n.t("layout.a", lang), icon: "sidebar.left")
            layoutBtn(.posterGrid, label: L10n.t("layout.b", lang), icon: "square.grid.2x2")
        }
        .padding(2)
        .background(SandFlatTheme.subSurface, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                .strokeBorder(SandFlatTheme.border, lineWidth: 1)
        )
    }

    private func layoutBtn(_ mode: AppLayoutMode, label: String, icon: String) -> some View {
        let active = store.layoutMode == mode
        return Button {
            store.layoutMode = mode
            if mode == .calendarSplit {
                store.isGridDetailSheetOpen = false
            }
            if store.sidebarSection == .portals || store.sidebarSection == .settings || store.sidebarSection == .people {
                store.sidebarSection = .moviesCalendar
            }
        } label: {
            Label(label, systemImage: icon)
                .font(.system(size: 11.5, weight: .semibold))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .foregroundStyle(active ? Color.white : SandFlatTheme.textSecondary)
                .background(
                    active ? SandFlatTheme.accent : Color.clear,
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
        }
        .buttonStyle(.plain)
    }

    private var languageSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(AppLanguage.allCases) { option in
                let active = store.language == option
                Button {
                    store.language = option
                } label: {
                    Text(option.codeUpper)
                        .font(.system(size: 11.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .foregroundStyle(active ? Color.white : SandFlatTheme.textSecondary)
                        .background(
                            active ? SandFlatTheme.accent : Color.clear,
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(SandFlatTheme.subSurface, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                .strokeBorder(SandFlatTheme.border, lineWidth: 1)
        )
    }

    // MARK: - Corps principal (Bascule Calendrier A <-> Grille Cards B)

    @ViewBuilder
    private var mainBody: some View {
        HStack(spacing: 0) {
            sidebarColumnA
            Rectangle().fill(SandFlatTheme.border).frame(width: 1)

            switch store.sidebarSection {
            case .portals:
                PortalsOverviewView(store: store)
            case .settings:
                SettingsView(store: store)
            case .people:
                PeopleDirectoryView(store: store)
            default:
                if store.layoutMode == .calendarSplit {
                    listAndDetailColumns
                } else {
                    PosterGridView(store: store)
                }
            }
        }
    }

    // Vue A : Barre latérale avec icônes vectorielles
    private var sidebarColumnA: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.t("nav.header", lang).uppercased())
                .font(.system(size: 10.5, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(SandFlatTheme.textMuted)
                .padding(.horizontal, 10)
                .padding(.bottom, 4)

            ForEach(SidebarSection.allCases) { section in
                let active = store.sidebarSection == section
                let hovered = hoveredNav == section
                Button {
                    store.sidebarSection = section
                    if section == .moviesCalendar { store.kindFilter = .movie }
                    else if section == .seriesCalendar { store.kindFilter = .series }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: section.sfSymbol)
                            .font(.system(size: 13, weight: .medium))
                            .frame(width: 18)
                        Text(L10n.navTitle(section, lang))
                            .font(.system(size: 12.5, weight: active ? .semibold : .medium))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        if let count = navCount(for: section) {
                            Text("\(count)")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(active ? Color.white.opacity(0.86) : SandFlatTheme.textMuted)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .foregroundStyle(active ? Color.white : (hovered ? SandFlatTheme.textPrimary : SandFlatTheme.textSecondary))
                    .background(
                        active ? SandFlatTheme.accent : (hovered ? SandFlatTheme.rowHover : Color.clear),
                        in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .onHover { over in hoveredNav = over ? section : nil }
            }

            Spacer(minLength: 8)

            FlatMatCard(title: "\(L10n.t("portals.header", lang)) (\(lang.codeUpper))", background: SandFlatTheme.subSurface, padding: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(store.portalHealth) { p in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(p.isHealthy ? SandFlatTheme.success : SandFlatTheme.danger)
                                .frame(width: 6, height: 6)
                            Text(p.name)
                                .font(.system(size: 11.5))
                                .foregroundStyle(SandFlatTheme.textPrimary)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
        .padding(10)
        .frame(width: 212)
        .background(SandFlatTheme.chrome, ignoresSafeAreaEdges: [])
    }

    // Colonnes Liste Chronologique + Fiche Détaillée
    private var listAndDetailColumns: some View {
        HStack(spacing: 0) {
            listColumn
            Rectangle().fill(SandFlatTheme.border).frame(width: 1)
            detailColumn
        }
    }

    private var listColumn: some View {
        let items = store.displayedItems
        return VStack(spacing: 0) {
            HStack {
                Text(L10n.navTitle(store.sidebarSection, lang))
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(SandFlatTheme.textPrimary)
                Spacer()
                FlatTag(text: "\(items.count)")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(SandFlatTheme.windowBackground)

            Divider().overlay(SandFlatTheme.border)

            if store.isLoading && items.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                    Text(L10n.t("loading", lang))
                        .font(.system(size: 12))
                        .foregroundStyle(SandFlatTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SandFlatTheme.rowAlternate)
            } else if items.isEmpty {
                Text(L10n.t("empty.list", lang))
                    .font(.system(size: 12))
                    .foregroundStyle(SandFlatTheme.textSecondary)
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(SandFlatTheme.rowAlternate)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        if store.layoutMode == .calendarSplit {
                            ForEach(ReleaseBucket.allCases, id: \.rawValue) { bucket in
                                let group = items.filter { $0.bucket == bucket }
                                if !group.isEmpty {
                                    Text(L10n.bucketTitle(bucket, lang).uppercased())
                                        .font(.system(size: 10.5, weight: .bold))
                                        .tracking(0.4)
                                        .foregroundStyle(SandFlatTheme.accent)
                                        .padding(.horizontal, 12)
                                        .padding(.top, 10)
                                        .padding(.bottom, 2)
                                    ForEach(group) { item in
                                        listRow(item)
                                    }
                                }
                            }
                        } else {
                            ForEach(items) { item in
                                listRow(item)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
                .background(SandFlatTheme.rowAlternate)
            }
        }
        .frame(width: 288)
    }

    private func listRow(_ item: TheaterItem) -> some View {
        let selected = store.selectedItem?.id == item.id
        let hovered = hoveredRowID == item.id
        let bundle = item.bundle(for: lang)
        let trailersCount = bundle?.nativeTrailers.count ?? 0
        let isTrans = bundle?.isSynopsisTranslatedFromEnglish ?? false

        return Button {
            store.selectItem(item)
        } label: {
            HStack(spacing: 10) {
                PosterArtworkView(item: item, language: lang, width: 46, height: 66, compact: true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(bundle?.title ?? item.englishFallbackTitle)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(selected ? Color.white : SandFlatTheme.textPrimary)
                        .lineLimit(1)

                    Text("\(item.bestReleaseDateText(for: lang)) · \(item.runtimeText)")
                        .font(.system(size: 11))
                        .foregroundStyle(selected ? Color.white.opacity(0.85) : SandFlatTheme.textSecondary)
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    HStack(spacing: 4) {
                        FlatTag(
                            text: bundle?.sourcePortal ?? "TMDb",
                            tone: selected ? .onSelection : .neutral
                        )
                        if trailersCount > 0 {
                            FlatTag(
                                text: "▶ \(trailersCount)",
                                tone: selected ? .onSelection : .accent
                            )
                        } else {
                            FlatTag(
                                text: "0 vid.",
                                tone: selected ? .onSelection : .neutral
                            )
                        }
                        if isTrans {
                            FlatTag(
                                text: L10n.t("badge.trad.short", lang),
                                tone: selected ? .onSelection : .warn
                            )
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(8)
            .background(
                rowBackground(selected: selected, hovered: hovered),
                in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                    .strokeBorder(selected ? Color.clear : SandFlatTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .onHover { over in hoveredRowID = over ? item.id : nil }
    }

    private func rowBackground(selected: Bool, hovered: Bool) -> Color {
        if selected { return SandFlatTheme.accent }
        if hovered { return SandFlatTheme.rowHover }
        return SandFlatTheme.panelSurface
    }

    @ViewBuilder
    private var detailColumn: some View {
        Group {
            if let selected = store.selectedItem {
                DetailView(store: store, item: selected)
            } else {
                Text(L10n.t("empty.list", lang))
                    .foregroundStyle(SandFlatTheme.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(SandFlatTheme.windowBackground)
            }
        }
        .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
    }

    private func navCount(for section: SidebarSection) -> Int? {
        switch section {
        case .moviesCalendar: return store.items.filter { $0.kind == .movie }.count
        case .seriesCalendar: return store.items.filter { $0.kind == .series }.count
        case .watchlist: return store.watchlistCount
        default: return nil
        }
    }
}
