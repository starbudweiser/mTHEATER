import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case fr
    case en
    case it
    case es

    var id: String { rawValue }

    var codeUpper: String { rawValue.uppercased() }

    var displayName: String {
        switch self {
        case .fr: return "Français"
        case .en: return "English"
        case .it: return "Italiano"
        case .es: return "Español"
        }
    }

    var tmdbLocale: String {
        switch self {
        case .fr: return "fr-FR"
        case .en: return "en-US"
        case .it: return "it-IT"
        case .es: return "es-ES"
        }
    }

    var regionCode: String {
        switch self {
        case .fr: return "FR"
        case .en: return "US"
        case .it: return "IT"
        case .es: return "ES"
        }
    }

    var activePortalsSummary: String {
        switch self {
        case .fr: return "AlloCiné · TMDb FR"
        case .en: return "Rotten Tomatoes · TVMaze · TMDb"
        case .it: return "MYmovies · ComingSoon · TMDb"
        case .es: return "SensaCine · TMDb ES"
        }
    }

    var activePortalNames: [String] {
        switch self {
        case .fr: return ["AlloCiné", "TMDb fr-FR"]
        case .en: return ["Rotten Tomatoes", "TVMaze", "TMDb en-US"]
        case .it: return ["MYmovies.it", "ComingSoon.it", "TMDb it-IT"]
        case .es: return ["SensaCine", "TMDb es-ES"]
        }
    }

    static func detectSystemLanguage() -> AppLanguage {
        for preferred in Locale.preferredLanguages {
            let prefix = String(preferred.prefix(2)).lowercased()
            if let lang = AppLanguage(rawValue: prefix) {
                return lang
            }
        }
        return .fr
    }
}

enum MediaKind: String, CaseIterable, Codable, Sendable {
    case movie
    case series
}

enum MediaKindFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case movie
    case series
    var id: String { rawValue }
}

enum AppLayoutMode: String, CaseIterable, Identifiable, Sendable {
    case calendarSplit = "A"
    case posterGrid = "B"
    var id: String { rawValue }
}

enum SidebarSection: Int, CaseIterable, Identifiable, Sendable {
    case moviesCalendar = 0
    case seriesCalendar = 1
    case search = 2
    case watchlist = 3
    case people = 4
    case portals = 5
    case settings = 6

    var id: Int { rawValue }

    var sfSymbol: String {
        switch self {
        case .moviesCalendar: return "film"
        case .seriesCalendar: return "tv"
        case .search: return "magnifyingglass"
        case .watchlist: return "bookmark"
        case .people: return "person.2"
        case .portals: return "globe"
        case .settings: return "slider.horizontal.3"
        }
    }
}

enum ReleaseBucket: Int, CaseIterable, Comparable, Sendable {
    case thisWeek = 0
    case nextWeek = 1
    case nextMonth = 2
    case later = 3

    static func < (lhs: ReleaseBucket, rhs: ReleaseBucket) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    static func from(date: Date?, reference: Date = Date()) -> ReleaseBucket {
        guard let date else { return .later }
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: reference), to: cal.startOfDay(for: date)).day ?? 60
        if days >= -7 && days <= 7 { return .thisWeek }
        if days > 7 && days <= 14 { return .nextWeek }
        if days > 14 && days <= 45 { return .nextMonth }
        return .later
    }
}

struct TrailerItem: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let title: String
    let language: AppLanguage
    let sourceName: String
    let duration: String
    let streamURL: URL?
    let webPageURL: URL?
    let thumbnailURL: URL?

    var playableURL: URL? { streamURL ?? webPageURL }
    var isDirectVideo: Bool {
        guard let url = streamURL else { return false }
        let ext = url.pathExtension.lowercased()
        return ["mp4", "m4v", "mov", "m3u8"].contains(ext)
    }
}

struct CastMember: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let name: String
    let role: String
    let profileImageURL: URL?
    let detailURL: URL?
    let tmdbPersonID: Int?
    let tvmazePersonID: Int?
    var knownBioByLang: [String: String] = [:]
}

struct RegionalRelease: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let countryCode: String
    let dateText: String
    let portalName: String
}

/// Contenu strictement localisé pour UNE langue donnée.
/// Les médias (affiche, bandes-annonces, photos) restent vides/absents s'ils n'existent pas nativement dans cette langue.
struct LocalizedMediaBundle: Hashable, Codable, Sendable {
    var language: AppLanguage
    var title: String
    var synopsis: String
    var isSynopsisTranslatedFromEnglish: Bool
    var genres: [String]
    var releaseDateText: String
    var releaseDate: Date?
    var sourcePortal: String
    var portalDetailURL: URL?
    var nativePosterURL: URL?
    var nativeTrailers: [TrailerItem]
    var nativePhotoURLs: [URL]
}

struct TheaterItem: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let kind: MediaKind
    var tmdbID: Int?
    var imdbID: String?
    var runtimeText: String
    var releaseDate: Date?
    var accentPairHex: [String]
    var localized: [String: LocalizedMediaBundle]
    var englishFallbackTitle: String
    var englishFallbackSynopsis: String
    var cast: [CastMember]
    var releases: [RegionalRelease]

    func bundle(for language: AppLanguage) -> LocalizedMediaBundle? {
        localized[language.rawValue]
    }

    var bucket: ReleaseBucket {
        ReleaseBucket.from(date: releaseDate)
    }

    func bestReleaseDateText(for language: AppLanguage) -> String {
        if let text = localized[language.rawValue]?.releaseDateText, !text.isEmpty {
            return text
        }
        if let date = releaseDate {
            let f = DateFormatter()
            f.locale = Locale(identifier: language.tmdbLocale)
            f.dateStyle = .medium
            return f.string(from: date)
        }
        return localized["en"]?.releaseDateText ?? "—"
    }
}

struct PersonCredit: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let title: String
    let role: String
    let dateText: String
    let portalURL: URL?
}

struct PersonDetails: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let name: String
    let role: String
    let profileImageURL: URL?
    let biography: String
    let isTranslatedFromEnglish: Bool
    let birthPlace: String?
    let birthDate: String?
    let credits: [PersonCredit]
    let sourcePortal: String
}

struct PortalHealth: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let language: AppLanguage
    var statusText: String
    var isHealthy: Bool
    var itemCount: Int
}
