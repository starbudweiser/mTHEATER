import AppKit
import Foundation
import SwiftUI

@MainActor
final class TheaterStore: ObservableObject {
    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Keys.language)
            if oldValue != language {
                Task { await reloadAll() }
            }
        }
    }

    @Published var layoutMode: AppLayoutMode {
        didSet { UserDefaults.standard.set(layoutMode.rawValue, forKey: Keys.layout) }
    }

    @Published var themeMode: AppThemeMode {
        didSet {
            UserDefaults.standard.set(themeMode.rawValue, forKey: Keys.theme)
            applyAppearance()
        }
    }

    @Published var sidebarSection: SidebarSection = .moviesCalendar {
        didSet {
            switch sidebarSection {
            case .moviesCalendar: kindFilter = .movie
            case .seriesCalendar: kindFilter = .series
            default: break
            }
        }
    }

    @Published var kindFilter: MediaKindFilter = .all
    @Published var searchQuery: String = ""
    @Published var items: [TheaterItem] = []
    @Published var selectedItemID: String?
    @Published var watchlistIDs: Set<String> = []
    @Published var watchlistItems: [TheaterItem] = []
    @Published var portalHealth: [PortalHealth] = []

    @Published var isLoading: Bool = false
    @Published var isEnrichingDetail: Bool = false
    @Published var isSearchingRemote: Bool = false

    // Lecteur vidéo glissant pleine interface + tiroir fiche (Vue Grille)
    @Published var isVideoOverlayOpen: Bool = false
    @Published var activeTrailerIndex: Int = 0
    @Published var isGridDetailSheetOpen: Bool = false

    // Fiche personne
    @Published var activePersonDetails: PersonDetails?
    @Published var isLoadingPerson: Bool = false

    // Clé TMDb optionnelle dans Keychain
    @Published var tmdbApiKey: String {
        didSet { KeychainStore.save(tmdbApiKey, account: Keys.tmdbAccount) }
    }

    private var enrichedItemIDs: Set<String> = []
    private var loadTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private let watchlistURL: URL
    private let watchlistItemsURL: URL

    private enum Keys {
        static let language = "mtheater.language"
        static let layout = "mtheater.layout.defaultGrid"
        static let theme = "mtheater.theme"
        static let tmdbAccount = "tmdb_api_key"
    }

    init() {
        let savedLang = UserDefaults.standard.string(forKey: Keys.language).flatMap(AppLanguage.init(rawValue:))
        self.language = savedLang ?? AppLanguage.detectSystemLanguage()

        let savedLayout = UserDefaults.standard.string(forKey: Keys.layout).flatMap(AppLayoutMode.init(rawValue:))
        self.layoutMode = savedLayout ?? .posterGrid

        let savedTheme = UserDefaults.standard.string(forKey: Keys.theme).flatMap(AppThemeMode.init(rawValue:))
        self.themeMode = savedTheme ?? .light

        self.tmdbApiKey = KeychainStore.load(account: Keys.tmdbAccount)

        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent(AppEdition.dataFolderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.watchlistURL = dir.appendingPathComponent("watchlist.json")
        self.watchlistItemsURL = dir.appendingPathComponent("watchlist_items.json")

        if let data = try? Data(contentsOf: watchlistURL),
           let savedWatchlist = try? JSONDecoder().decode([String].self, from: data) {
            self.watchlistIDs = Set(savedWatchlist)
        }
        if let itemsData = try? Data(contentsOf: watchlistItemsURL),
           let savedItems = try? JSONDecoder().decode([TheaterItem].self, from: itemsData) {
            self.watchlistItems = savedItems
            self.watchlistIDs.formUnion(savedItems.map(\.id))
        }

        applyAppearance()
        Task { await reloadAll() }
    }

    func applyAppearance() {
        NSApp?.appearance = themeMode.nsAppearance
    }

    var displayableWatchlistItems: [TheaterItem] {
        var byID: [String: TheaterItem] = [:]
        for item in watchlistItems where watchlistIDs.contains(item.id) {
            byID[item.id] = item
        }
        for item in items where watchlistIDs.contains(item.id) {
            byID[item.id] = item
        }
        return Array(byID.values).sorted { ($0.releaseDate ?? .distantFuture) < ($1.releaseDate ?? .distantFuture) }
    }

    var watchlistCount: Int {
        displayableWatchlistItems.count
    }

    var displayedItems: [TheaterItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let sourceItems = (sidebarSection == .watchlist) ? displayableWatchlistItems : items
        return sourceItems.filter { item in
            switch kindFilter {
            case .all: break
            case .movie: if item.kind != .movie { return false }
            case .series: if item.kind != .series { return false }
            }
            if !q.isEmpty {
                let title = item.localized[language.rawValue]?.title ?? item.englishFallbackTitle
                let syn = item.localized[language.rawValue]?.synopsis ?? item.englishFallbackSynopsis
                return title.localizedCaseInsensitiveContains(q)
                    || syn.localizedCaseInsensitiveContains(q)
                    || item.cast.contains(where: { $0.name.localizedCaseInsensitiveContains(q) })
            }
            return true
        }
    }

    var selectedItem: TheaterItem? {
        if let id = selectedItemID, let found = displayedItems.first(where: { $0.id == id }) {
            return found
        }
        return displayedItems.first
    }

    var allKnownPeople: [CastMember] {
        var seen = Set<String>()
        var result: [CastMember] = []
        for item in items {
            for c in item.cast {
                if seen.insert(c.name).inserted {
                    result.append(c)
                }
            }
        }
        return result
    }

    func reloadAll() async {
        loadTask?.cancel()
        let currentLang = language
        let currentKey = tmdbApiKey

        isLoading = true
        enrichedItemIDs.removeAll()

        let task = Task {
            let result = await PortalAggregator.shared.fetchUpcoming(for: currentLang, tmdbKey: currentKey)
            guard !Task.isCancelled, self.language == currentLang else { return }
            self.items = result.items
            self.portalHealth = result.health
            self.backfillWatchlistItems(from: result.items)
            self.isLoading = false

            if self.selectedItemID == nil || !self.displayedItems.contains(where: { $0.id == self.selectedItemID }) {
                self.selectedItemID = self.displayedItems.first?.id
            }
            if let first = self.selectedItem {
                await self.enrichIfNeeded(item: first)
            }
            let topItems = Array(self.displayedItems.prefix(6))
            for item in topItems {
                guard !Task.isCancelled, self.language == currentLang else { break }
                await self.enrichIfNeeded(item: item)
            }
        }
        loadTask = task
        await task.value
    }

    func selectItem(_ item: TheaterItem) {
        selectedItemID = item.id
        activeTrailerIndex = 0
        Task {
            await enrichIfNeeded(item: item)
        }
    }

    func openGridDetail(for item: TheaterItem) {
        selectItem(item)
        withAnimation(.spring(response: 0.30, dampingFraction: 0.88)) {
            isGridDetailSheetOpen = true
        }
    }

    func closeGridDetail() {
        withAnimation(.spring(response: 0.26, dampingFraction: 0.90)) {
            isGridDetailSheetOpen = false
        }
    }

    func enrichIfNeeded(item: TheaterItem) async {
        let key = "\(language.rawValue)|\(item.id)"
        guard !enrichedItemIDs.contains(key) else { return }
        enrichedItemIDs.insert(key)

        isEnrichingDetail = true
        let enriched = await PortalAggregator.shared.enrichDetail(for: item, language: language, tmdbKey: tmdbApiKey)
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx] = enriched
        }
        isEnrichingDetail = false
    }

    func triggerSearch() {
        searchTask?.cancel()
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchTask = Task {
            isSearchingRemote = true
            let merged = await PortalAggregator.shared.search(
                query: query,
                language: language,
                existing: items,
                tmdbKey: tmdbApiKey
            )
            guard !Task.isCancelled else { return }
            self.items = merged
            self.selectedItemID = self.displayedItems.first?.id
            self.isSearchingRemote = false
            if let first = self.selectedItem {
                await self.enrichIfNeeded(item: first)
            }
        }
    }

    func openVideoPlayer(trailerIndex: Int = 0) {
        activeTrailerIndex = trailerIndex
        withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
            isVideoOverlayOpen = true
        }
    }

    func closeVideoPlayer() {
        withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
            isVideoOverlayOpen = false
        }
    }

    func openPerson(_ member: CastMember) {
        isLoadingPerson = true
        activePersonDetails = PersonDetails(
            id: member.id,
            name: member.name,
            role: member.role,
            profileImageURL: member.profileImageURL,
            biography: "…",
            isTranslatedFromEnglish: false,
            birthPlace: nil,
            birthDate: nil,
            credits: [],
            sourcePortal: language.activePortalNames.first ?? "mTHEATER"
        )
        Task {
            let details = await TMDbService.shared.fetchPersonDetails(member: member, language: language, apiKey: tmdbApiKey)
            self.activePersonDetails = details
            self.isLoadingPerson = false
        }
    }

    func closePerson() {
        activePersonDetails = nil
        isLoadingPerson = false
    }

    func toggleWatchlist(for item: TheaterItem) {
        if watchlistIDs.contains(item.id) {
            watchlistIDs.remove(item.id)
            watchlistItems.removeAll { $0.id == item.id }
        } else {
            watchlistIDs.insert(item.id)
            watchlistItems.removeAll { $0.id == item.id }
            watchlistItems.append(item)
        }
        persistWatchlist()
    }

    private func backfillWatchlistItems(from loadedItems: [TheaterItem]) {
        var changed = false
        for item in loadedItems where watchlistIDs.contains(item.id) {
            if let idx = watchlistItems.firstIndex(where: { $0.id == item.id }) {
                watchlistItems[idx] = item
            } else {
                watchlistItems.append(item)
            }
            changed = true
        }
        if changed {
            persistWatchlist()
        }
    }

    private func persistWatchlist() {
        if let data = try? JSONEncoder().encode(Array(watchlistIDs)) {
            try? data.write(to: watchlistURL, options: .atomic)
        }
        if let itemsData = try? JSONEncoder().encode(watchlistItems) {
            try? itemsData.write(to: watchlistItemsURL, options: .atomic)
        }
    }
}
