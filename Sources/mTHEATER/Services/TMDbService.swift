import Foundation

actor TMDbService {
    static let shared = TMDbService()
    private let baseURL = "https://api.themoviedb.org/3"
    private let imageBase = "https://image.tmdb.org/t/p"
    private let session: URLSession

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 12
        self.session = URLSession(configuration: cfg)
    }

    func fetchUpcoming(language: AppLanguage, apiKey: String) async -> [TheaterItem] {
        async let moviesDataTask = requestData(
            path: "/movie/upcoming",
            query: [
                URLQueryItem(name: "language", value: language.tmdbLocale),
                URLQueryItem(name: "region", value: language.regionCode),
                URLQueryItem(name: "page", value: "1")
            ],
            apiKey: apiKey
        )
        async let seriesDataTask = requestData(
            path: "/tv/on_the_air",
            query: [
                URLQueryItem(name: "language", value: language.tmdbLocale),
                URLQueryItem(name: "page", value: "1")
            ],
            apiKey: apiKey
        )
        let (moviesData, seriesData) = await (moviesDataTask, seriesDataTask)
        let moviesJSON = decodeObject(moviesData)
        let seriesJSON = decodeObject(seriesData)
        var items: [TheaterItem] = []

        if let results = moviesJSON?["results"] as? [[String: Any]] {
            for (idx, row) in results.prefix(15).enumerated() {
                if let item = buildItem(from: row, kind: .movie, language: language, index: idx) {
                    items.append(item)
                }
            }
        }
        if let results = seriesJSON?["results"] as? [[String: Any]] {
            for (idx, row) in results.prefix(12).enumerated() {
                if let item = buildItem(from: row, kind: .series, language: language, index: idx + 2) {
                    items.append(item)
                }
            }
        }
        return items
    }

    func searchMulti(query: String, language: AppLanguage, apiKey: String) async -> [TheaterItem] {
        guard let json = await requestJSON(
            path: "/search/multi",
            query: [
                URLQueryItem(name: "query", value: query),
                URLQueryItem(name: "language", value: language.tmdbLocale),
                URLQueryItem(name: "include_adult", value: "false")
            ],
            apiKey: apiKey
        ), let results = json["results"] as? [[String: Any]] else {
            return []
        }

        var items: [TheaterItem] = []
        for (idx, row) in results.prefix(15).enumerated() {
            let mediaType = row["media_type"] as? String ?? "movie"
            if mediaType == "movie" {
                if let it = buildItem(from: row, kind: .movie, language: language, index: idx) { items.append(it) }
            } else if mediaType == "tv" {
                if let it = buildItem(from: row, kind: .series, language: language, index: idx) { items.append(it) }
            }
        }
        return items
    }

    func enrichItem(_ item: TheaterItem, tmdbID: Int, language: AppLanguage, apiKey: String) async -> TheaterItem {
        let endpoint = item.kind == .movie ? "/movie/\(tmdbID)" : "/tv/\(tmdbID)"
        async let localDataTask = requestData(
            path: endpoint,
            query: [
                URLQueryItem(name: "language", value: language.tmdbLocale),
                URLQueryItem(name: "append_to_response", value: "credits,videos,images,release_dates"),
                URLQueryItem(name: "include_image_language", value: language.rawValue),
                URLQueryItem(name: "include_video_language", value: language.rawValue)
            ],
            apiKey: apiKey
        )
        async let enDataTask = language == .en ? nil : requestData(
            path: endpoint,
            query: [URLQueryItem(name: "language", value: "en-US")],
            apiKey: apiKey
        )

        let (localData, enData) = await (localDataTask, enDataTask)
        guard let json = decodeObject(localData) else { return item }
        let enJSON = decodeObject(enData)

        var updated = item
        if let enOverview = enJSON?["overview"] as? String, !enOverview.isEmpty {
            updated.englishFallbackSynopsis = enOverview
        }
        if let enTitle = (enJSON?["title"] as? String) ?? (enJSON?["name"] as? String), !enTitle.isEmpty {
            updated.englishFallbackTitle = enTitle
        }

        var bundle = updated.localized[language.rawValue] ?? LocalizedMediaBundle(
            language: language,
            title: (json["title"] as? String) ?? (json["name"] as? String) ?? updated.englishFallbackTitle,
            synopsis: "",
            isSynopsisTranslatedFromEnglish: false,
            genres: [],
            releaseDateText: updated.bestReleaseDateText(for: language),
            releaseDate: updated.releaseDate,
            sourcePortal: "TMDb \(language.tmdbLocale)",
            portalDetailURL: URL(string: "https://www.themoviedb.org/\(item.kind == .movie ? "movie" : "tv")/\(tmdbID)?language=\(language.tmdbLocale)"),
            nativePosterURL: nil,
            nativeTrailers: [],
            nativePhotoURLs: []
        )

        if let overview = json["overview"] as? String, !overview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            bundle.synopsis = overview
            bundle.isSynopsisTranslatedFromEnglish = false
        }
        if let runtime = json["runtime"] as? Int, runtime > 0 {
            updated.runtimeText = "\(runtime / 60)h \(String(format: "%02d", runtime % 60))"
        }
        if let genresArr = json["genres"] as? [[String: Any]] {
            bundle.genres = genresArr.compactMap { $0["name"] as? String }
        }

        // Règle stricte : affiches uniquement si iso_639_1 == language.rawValue
        if let images = json["images"] as? [String: Any],
           let posters = images["posters"] as? [[String: Any]] {
            let nativePoster = posters.first(where: { ($0["iso_639_1"] as? String) == language.rawValue })
            if let path = nativePoster?["file_path"] as? String {
                bundle.nativePosterURL = URL(string: "\(imageBase)/w500\(path)")
            } else {
                bundle.nativePosterURL = nil
            }
            if let backdrops = images["backdrops"] as? [[String: Any]] {
                bundle.nativePhotoURLs = backdrops
                    .filter { ($0["iso_639_1"] as? String) == language.rawValue }
                    .prefix(4)
                    .compactMap { ($0["file_path"] as? String).flatMap { URL(string: "\(imageBase)/w780\($0)") } }
            }
        }

        // Règle stricte : vidéos uniquement si iso_639_1 == language.rawValue
        if let videos = json["videos"] as? [String: Any],
           let vResults = videos["results"] as? [[String: Any]] {
            let nativeVideos = vResults.filter { ($0["iso_639_1"] as? String) == language.rawValue }
            bundle.nativeTrailers = nativeVideos.prefix(4).compactMap { v in
                guard let key = v["key"] as? String,
                      let site = v["site"] as? String, site.lowercased() == "youtube",
                      let vName = v["name"] as? String else { return nil }
                let embedURL = URL(string: "https://www.youtube.com/embed/\(key)?autoplay=1&rel=0")
                return TrailerItem(
                    id: "yt_\(key)",
                    title: vName,
                    language: language,
                    sourceName: "TMDb \(language.codeUpper)",
                    duration: (v["type"] as? String) ?? "Trailer",
                    streamURL: nil,
                    webPageURL: embedURL,
                    thumbnailURL: URL(string: "https://img.youtube.com/vi/\(key)/hqdefault.jpg")
                )
            }
        }

        // Casting
        if let credits = json["credits"] as? [String: Any],
           let castArr = credits["cast"] as? [[String: Any]] {
            updated.cast = castArr.prefix(8).compactMap { c in
                guard let id = c["id"] as? Int, let name = c["name"] as? String else { return nil }
                let character = (c["character"] as? String) ?? "Cast"
                let profile = (c["profile_path"] as? String).flatMap { URL(string: "\(imageBase)/w185\($0)") }
                return CastMember(id: "tmdb_p_\(id)", name: name, role: character, profileImageURL: profile, detailURL: nil, tmdbPersonID: id, tvmazePersonID: nil)
            }
        }

        // Dates régionales FR / US / IT / ES
        if let relDates = json["release_dates"] as? [String: Any],
           let countries = relDates["results"] as? [[String: Any]] {
            let wanted = ["FR", "US", "IT", "ES"]
            var regional: [RegionalRelease] = []
            for code in wanted {
                if let entry = countries.first(where: { ($0["iso_3166_1"] as? String) == code }),
                   let dates = entry["release_dates"] as? [[String: Any]],
                   let firstDate = (dates.first?["release_date"] as? String)?.prefix(10) {
                    regional.append(RegionalRelease(id: "\(code)_\(tmdbID)", countryCode: code, dateText: String(firstDate), portalName: "TMDb"))
                }
            }
            if !regional.isEmpty { updated.releases = regional }
        }

        updated.localized[language.rawValue] = bundle
        return updated
    }

    func fetchPersonDetails(member: CastMember, language: AppLanguage, apiKey: String) async -> PersonDetails {
        // 1. TMDb Person si disponible
        if let pID = member.tmdbPersonID, !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            async let localDataTask = requestData(
                path: "/person/\(pID)",
                query: [
                    URLQueryItem(name: "language", value: language.tmdbLocale),
                    URLQueryItem(name: "append_to_response", value: "combined_credits")
                ],
                apiKey: apiKey
            )
            async let enDataTask = language == .en ? nil : requestData(
                path: "/person/\(pID)",
                query: [URLQueryItem(name: "language", value: "en-US")],
                apiKey: apiKey
            )
            let (localData, enData) = await (localDataTask, enDataTask)
            let localJSON = decodeObject(localData)
            let enJSON = decodeObject(enData)
            if let json = localJSON {
                var bio = (json["biography"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                var translated = false
                if bio.isEmpty, language != .en,
                   let enBio = (enJSON?["biography"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !enBio.isEmpty {
                    let res = await TranslationEngine.shared.translateFromEnglish(enBio, to: language)
                    bio = res.text
                    translated = res.didTranslate
                }
                let profile = (json["profile_path"] as? String).flatMap { URL(string: "\(imageBase)/w300\($0)") } ?? member.profileImageURL
                var credits: [PersonCredit] = []
                if let cc = json["combined_credits"] as? [String: Any],
                   let cast = cc["cast"] as? [[String: Any]] {
                    credits = cast.prefix(6).compactMap { row in
                        let title = (row["title"] as? String) ?? (row["name"] as? String) ?? ""
                        guard !title.isEmpty else { return nil }
                        let date = (row["release_date"] as? String) ?? (row["first_air_date"] as? String) ?? "—"
                        let role = (row["character"] as? String) ?? member.role
                        return PersonCredit(id: "c_\(title)_\(date)", title: title, role: role, dateText: date, portalURL: nil)
                    }
                }
                return PersonDetails(
                    id: member.id,
                    name: (json["name"] as? String) ?? member.name,
                    role: member.role,
                    profileImageURL: profile,
                    biography: bio.isEmpty ? L10n.t("no.synopsis", language) : bio,
                    isTranslatedFromEnglish: translated,
                    birthPlace: json["place_of_birth"] as? String,
                    birthDate: json["birthday"] as? String,
                    credits: credits,
                    sourcePortal: "TMDb \(language.codeUpper)"
                )
            }
        }

        // 2. TVMaze Person si disponible
        if let tvmID = member.tvmazePersonID,
           let url = URL(string: "https://api.tvmaze.com/people/\(tvmID)?embed=castcredits"),
           let data = try? await HTMLTools.fetchData(url: url),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let country = (json["country"] as? [String: Any])?["name"] as? String
            let birthday = json["birthday"] as? String
            let bioEN = [country, birthday].compactMap { $0 }.joined(separator: " · ")
            let bioFinal: String
            let didTrans: Bool
            if !bioEN.isEmpty && language != .en {
                let res = await TranslationEngine.shared.translateFromEnglish("Born \(birthday ?? ""), \(country ?? "")", to: language)
                bioFinal = res.text
                didTrans = res.didTranslate
            } else {
                bioFinal = bioEN.isEmpty ? member.role : bioEN
                didTrans = false
            }
            return PersonDetails(
                id: member.id,
                name: member.name,
                role: member.role,
                profileImageURL: member.profileImageURL,
                biography: bioFinal,
                isTranslatedFromEnglish: didTrans,
                birthPlace: country,
                birthDate: birthday,
                credits: [],
                sourcePortal: "TVMaze"
            )
        }

        // 3. Fallback bio portail (AlloCiné / SensaCine / RT / ComingSoon)
        if let detailURL = member.detailURL,
           let html = try? await HTMLTools.fetchHTML(url: detailURL) {
            let rawDesc = HTMLTools.firstMatch(pattern: #"property="og:description"\s+content="([^"]+)""#, in: html) ?? ""
            let bio = HTMLTools.decodeEntities(rawDesc).trimmingCharacters(in: .whitespacesAndNewlines)
            return PersonDetails(
                id: member.id,
                name: member.name,
                role: member.role,
                profileImageURL: member.profileImageURL,
                biography: bio.isEmpty ? member.role : bio,
                isTranslatedFromEnglish: false,
                birthPlace: nil,
                birthDate: nil,
                credits: [],
                sourcePortal: detailURL.host ?? "Portal"
            )
        }

        return PersonDetails(
            id: member.id,
            name: member.name,
            role: member.role,
            profileImageURL: member.profileImageURL,
            biography: member.knownBioByLang[language.rawValue] ?? member.role,
            isTranslatedFromEnglish: false,
            birthPlace: nil,
            birthDate: nil,
            credits: [],
            sourcePortal: "mTHEATER"
        )
    }

    private func buildItem(from row: [String: Any], kind: MediaKind, language: AppLanguage, index: Int) -> TheaterItem? {
        guard let id = row["id"] as? Int else { return nil }
        let title = (row["title"] as? String) ?? (row["name"] as? String) ?? ""
        guard !title.isEmpty else { return nil }
        let overview = (row["overview"] as? String) ?? ""
        let dateStr = (row["release_date"] as? String) ?? (row["first_air_date"] as? String) ?? ""
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        let date = f.date(from: dateStr)
        let origLang = (row["original_language"] as? String) ?? ""
        // On n'affiche l'affiche que si l'œuvre est originaire de la langue choisie (sinon /images vérifiera la langue exacte)
        let posterURL: URL? = (origLang == language.rawValue)
            ? (row["poster_path"] as? String).flatMap { URL(string: "\(imageBase)/w500\($0)") }
            : nil

        let bundle = LocalizedMediaBundle(
            language: language,
            title: title,
            synopsis: overview,
            isSynopsisTranslatedFromEnglish: false,
            genres: [],
            releaseDateText: dateStr,
            releaseDate: date,
            sourcePortal: "TMDb \(language.tmdbLocale)",
            portalDetailURL: URL(string: "https://www.themoviedb.org/\(kind == .movie ? "movie" : "tv")/\(id)?language=\(language.tmdbLocale)"),
            nativePosterURL: posterURL,
            nativeTrailers: [],
            nativePhotoURLs: []
        )
        return TheaterItem(
            id: "tmdb_\(kind.rawValue)_\(id)",
            kind: kind,
            tmdbID: id,
            imdbID: nil,
            runtimeText: kind == .movie ? "Movie" : "Series",
            releaseDate: date,
            accentPairHex: ["#7D4349", "#231416"],
            localized: [language.rawValue: bundle],
            englishFallbackTitle: (row["original_title"] as? String) ?? (row["original_name"] as? String) ?? title,
            englishFallbackSynopsis: language == .en ? overview : "",
            cast: [],
            releases: [RegionalRelease(id: "\(language.regionCode)_\(id)", countryCode: language.regionCode, dateText: dateStr, portalName: "TMDb")]
        )
    }

    private func decodeObject(_ data: Data?) -> [String: Any]? {
        guard let data,
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return obj
    }

    private func requestJSON(path: String, query: [URLQueryItem], apiKey: String) async -> [String: Any]? {
        let data = await requestData(path: path, query: query, apiKey: apiKey)
        return decodeObject(data)
    }

    private func requestData(path: String, query: [URLQueryItem], apiKey: String) async -> Data? {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, var comps = URLComponents(string: baseURL + path) else { return nil }
        let isBearer = key.count > 40 || key.contains(".")
        var items = query
        if !isBearer {
            items.append(URLQueryItem(name: "api_key", value: key))
        }
        comps.queryItems = items
        guard let url = comps.url else { return nil }
        var req = URLRequest(url: url)
        if isBearer {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            return nil
        }
        return data
    }
}
