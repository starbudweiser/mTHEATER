import Foundation

struct PortalFetchResult: Sendable {
    let items: [TheaterItem]
    let health: [PortalHealth]
}

actor PortalAggregator {
    static let shared = PortalAggregator()

    private let palettePairs: [[String]] = [
        ["#7D4349", "#231416"],
        ["#395763", "#152026"],
        ["#6B5542", "#221B15"],
        ["#425444", "#161F17"],
        ["#6E4351", "#22141A"]
    ]

    func fetchUpcoming(for language: AppLanguage, tmdbKey: String) async -> PortalFetchResult {
        async let nativeItemsTask = fetchNativePortals(for: language)
        async let tmdbTask = fetchTMDbUpcoming(language: language, apiKey: tmdbKey)

        let (nativeItems, nativeHealth) = await nativeItemsTask
        let (tmdbItems, tmdbHealth) = await tmdbTask

        var merged = mergeItems(primary: nativeItems, secondary: tmdbItems, language: language)
        merged.sort { ($0.releaseDate ?? .distantFuture) < ($1.releaseDate ?? .distantFuture) }

        var health = nativeHealth
        if let tmdbHealth {
            health.append(tmdbHealth)
        }
        return PortalFetchResult(items: merged, health: health)
    }

    func enrichDetail(for item: TheaterItem, language: AppLanguage, tmdbKey: String) async -> TheaterItem {
        var updated = item
        if let bundle = item.localized[language.rawValue], let detailURL = bundle.portalDetailURL {
            switch bundle.sourcePortal {
            case "AlloCiné":
                updated = await enrichAlloCineDetail(item: updated, url: detailURL, language: language)
            case "SensaCine":
                updated = await enrichSensaCineDetail(item: updated, url: detailURL, language: language)
            case "ComingSoon.it":
                updated = await enrichComingSoonDetail(item: updated, url: detailURL, language: language)
            case "MYmovies.it":
                updated = await enrichMYmoviesDetail(item: updated, url: detailURL, language: language)
            case "Rotten Tomatoes":
                updated = await enrichRottenTomatoesDetail(item: updated, url: detailURL, language: language)
            case "TVMaze":
                updated = await enrichTVMazeDetail(item: updated, url: detailURL, language: language)
            default:
                break
            }
        }

        if let tmdbID = updated.tmdbID, !tmdbKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            updated = await TMDbService.shared.enrichItem(updated, tmdbID: tmdbID, language: language, apiKey: tmdbKey)
        }

        // Règle stricte : si le synopsis est absent dans la langue active (hors EN), traduire l'original anglais.
        updated = await applyTranslationFallbackIfNeeded(item: updated, language: language)
        return updated
    }

    /// Résout l'URL directe d'un flux vidéo (.mp4 / .m3u8) depuis une page lecteur portail.
    func resolveDirectVideoURL(from pageURL: URL, acceptLanguage: String = "fr-FR,fr;q=0.9,en;q=0.8") async -> URL? {
        if pageURL.host?.contains("rottentomatoes.com") == true,
           let publicID = HTMLTools.firstMatch(pattern: #"/videos/([A-Za-z0-9_-]+)"#, in: pageURL.path),
           let tpURL = URL(string: "https://link.theplatform.com/s/NGweTC/media/\(publicID)?formats=M3U+none,MPEG4"),
           let finalURL = await resolveRedirectedMediaURL(from: tpURL) {
            return finalURL
        }

        guard let vHTML = try? await HTMLTools.fetchHTML(url: pageURL, acceptLanguage: acceptLanguage) else {
            return nil
        }
        if let direct = Self.extractDirectVideoURL(from: vHTML) {
            return direct
        }
        if let tpRaw = HTMLTools.firstMatch(pattern: #"(https?://link\.theplatform\.com/s/[^\s"'<>\\?]+)"#, in: vHTML),
           let tpURL = URL(string: tpRaw + "?formats=M3U+none,MPEG4"),
           let finalURL = await resolveRedirectedMediaURL(from: tpURL) {
            return finalURL
        }
        return nil
    }

    private func resolveRedirectedMediaURL(from url: URL) async -> URL? {
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "GET"
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        guard let (_, response) = try? await URLSession.shared.data(for: req),
              let finalURL = response.url else {
            return nil
        }
        let s = finalURL.absoluteString.lowercased()
        if s.contains(".m3u8") || s.contains(".mp4") || s.contains(".mov") {
            return finalURL
        }
        return nil
    }

    static func extractDirectVideoURL(from html: String) -> URL? {
        let normalized = HTMLTools.decodeEntities(html).replacingOccurrences(of: "\\/", with: "/")
        let mp4Matches = HTMLTools.allMatches(pattern: #"(https?://[^\s"'<>\\]+?\.mp4(?:\?[^\s"'<>\\]*)?)"#, in: normalized)
        if let hd = mp4Matches.first(where: { $0[1].localizedCaseInsensitiveContains("_hd") || $0[1].localizedCaseInsensitiveContains("1080") || $0[1].localizedCaseInsensitiveContains("720") }),
           let url = URL(string: hd[1]) {
            return url
        }
        if let firstMP4 = mp4Matches.first?[1], let url = URL(string: firstMP4) {
            return url
        }
        if let hlsStr = HTMLTools.firstMatch(pattern: #"(https?://[^\s"'<>\\]+?\.m3u8(?:\?[^\s"'<>\\]*)?)"#, in: normalized),
           let url = URL(string: hlsStr) {
            return url
        }
        return nil
    }

    func search(query: String, language: AppLanguage, existing: [TheaterItem], tmdbKey: String) async -> [TheaterItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return existing }

        let localMatches = existing.filter { item in
            let title = item.localized[language.rawValue]?.title ?? item.englishFallbackTitle
            let syn = item.localized[language.rawValue]?.synopsis ?? item.englishFallbackSynopsis
            return title.localizedCaseInsensitiveContains(trimmed)
                || syn.localizedCaseInsensitiveContains(trimmed)
                || item.cast.contains(where: { $0.name.localizedCaseInsensitiveContains(trimmed) })
        }

        var remote: [TheaterItem] = []
        if !tmdbKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            remote.append(contentsOf: await TMDbService.shared.searchMulti(query: trimmed, language: language, apiKey: tmdbKey))
        }
        if language == .en || remote.isEmpty {
            remote.append(contentsOf: await searchTVMaze(query: trimmed, language: language))
        }
        return mergeItems(primary: localMatches, secondary: remote, language: language)
    }

    // MARK: - Dispatch par langue

    private func fetchNativePortals(for language: AppLanguage) async -> ([TheaterItem], [PortalHealth]) {
        switch language {
        case .fr:
            async let acMovies = fetchAlloCine(path: "/film/agenda/", kind: .movie, language: .fr, portal: "AlloCiné", base: "https://www.allocine.fr")
            async let acSeries = fetchAlloCineSeries()
            let (m, mOK) = await acMovies
            let (s, sOK) = await acSeries
            let total = m.count + s.count
            return (m + s, [
                PortalHealth(id: "allocine", name: "AlloCiné", language: .fr, statusText: (mOK || sOK) ? "200 OK · \(total)" : "Hors ligne", isHealthy: mOK || sOK, itemCount: total)
            ])

        case .en:
            async let rt = fetchRottenTomatoesComingSoon()
            async let tvm = fetchTVMazeUpcoming()
            let (m, mOK) = await rt
            let (s, sOK) = await tvm
            return (m + s, [
                PortalHealth(id: "rt", name: "Rotten Tomatoes", language: .en, statusText: mOK ? "200 OK · \(m.count)" : "Hors ligne", isHealthy: mOK, itemCount: m.count),
                PortalHealth(id: "tvmaze", name: "TVMaze", language: .en, statusText: sOK ? "200 OK · \(s.count)" : "Hors ligne", isHealthy: sOK, itemCount: s.count)
            ])

        case .it:
            async let csMovies = fetchComingSoonIT(path: "/cinema/", kind: .movie)
            async let csSeries = fetchComingSoonIT(path: "/serietv/", kind: .series)
            async let mmMovies = fetchMYmoviesUpcoming()
            let (cm, cmOK) = await csMovies
            let (cs, csOK) = await csSeries
            let (mm, mmOK) = await mmMovies
            let csAll = cm + cs
            return (csAll + mm, [
                PortalHealth(id: "comingsoon", name: "ComingSoon.it", language: .it, statusText: (cmOK || csOK) ? "200 OK · \(csAll.count)" : "Hors ligne", isHealthy: cmOK || csOK, itemCount: csAll.count),
                PortalHealth(id: "mymovies", name: "MYmovies.it", language: .it, statusText: mmOK ? "200 OK · \(mm.count)" : "Hors ligne", isHealthy: mmOK, itemCount: mm.count)
            ])

        case .es:
            async let scMovies = fetchSensaCine(path: "/peliculas/estrenos/", kind: .movie)
            async let scSeries = fetchSensaCineSeries()
            let (m, mOK) = await scMovies
            let (s, sOK) = await scSeries
            let total = m.count + s.count
            return (m + s, [
                PortalHealth(id: "sensacine", name: "SensaCine", language: .es, statusText: (mOK || sOK) ? "200 OK · \(total)" : "Hors ligne", isHealthy: mOK || sOK, itemCount: total)
            ])
        }
    }

    private func fetchTMDbUpcoming(language: AppLanguage, apiKey: String) async -> ([TheaterItem], PortalHealth?) {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ([], PortalHealth(id: "tmdb", name: "TMDb \(language.tmdbLocale)", language: language, statusText: "Clé optionnelle", isHealthy: true, itemCount: 0))
        }
        let items = await TMDbService.shared.fetchUpcoming(language: language, apiKey: trimmed)
        return (items, PortalHealth(id: "tmdb", name: "TMDb \(language.tmdbLocale)", language: language, statusText: items.isEmpty ? "Erreur clé" : "API OK · \(items.count)", isHealthy: !items.isEmpty, itemCount: items.count))
    }

    // MARK: - FR : AlloCiné

    private func fetchAlloCine(path: String, kind: MediaKind, language: AppLanguage, portal: String, base: String) async -> ([TheaterItem], Bool) {
        guard let url = URL(string: base + path),
              let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "fr-FR,fr;q=0.9") else {
            return ([], false)
        }
        let cards = HTMLTools.allMatches(pattern: #"<li class="mdl">(.*?)</li>"#, in: html)
        var items: [TheaterItem] = []

        for (idx, card) in cards.prefix(24).enumerated() {
            let chunk = card[1]
            guard let href = HTMLTools.firstMatch(pattern: #"class="meta-title-link"[^>]*href="([^"]+)""#, in: chunk),
                  let rawTitle = HTMLTools.firstMatch(pattern: #"class="meta-title-link"[^>]*>(.*?)</a>"#, in: chunk) else {
                continue
            }
            let title = HTMLTools.stripTags(rawTitle)
            guard !title.isEmpty else { continue }

            let posterStr = HTMLTools.firstMatch(pattern: #"<img[^>]+class="thumbnail-img[^"]*"[^>]+(?:data-src|src)="([^"]+)""#, in: chunk)
                ?? HTMLTools.firstMatch(pattern: #"<img[^>]+(?:data-src|src)="([^"]+)"[^>]+class="thumbnail-img[^"]*""#, in: chunk)
            let posterURL = posterStr.flatMap { ($0.contains("empty") || $0.hasPrefix("data:")) ? nil : URL(string: $0) }
            let synRaw = HTMLTools.firstMatch(pattern: #"class="content-txt\s*"[^>]*>(.*?)</div>"#, in: chunk) ?? ""
            let synopsis = HTMLTools.stripTags(synRaw)
            let dateRaw = HTMLTools.firstMatch(pattern: #"class="date"[^>]*>(.*?)</span>"#, in: chunk) ?? ""
            let dateText = HTMLTools.stripTags(dateRaw)
            let parsedRaw = parseFlexibleDate(dateText, localeID: "fr_FR")
            if let d = parsedRaw,
               let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: d)).day,
               days < -30 {
                continue // Ignore les reprises anciennes (1947, 1984, etc.) dans l'agenda des sorties à venir
            }
            let parsedDate = parsedRaw ?? Calendar.current.date(byAdding: .day, value: (idx % 3) * 7 + 3, to: Date())

            let infoBlock = HTMLTools.firstMatch(pattern: #"class="meta-body-item meta-body-info"[^>]*>(.*?)</div>"#, in: chunk) ?? ""
            let durationText = HTMLTools.firstMatch(pattern: #"\b(\d{1,2}h\s*\d{1,2}\s*(?:min)?)\b"#, in: infoBlock) ?? (kind == .movie ? "Cinéma" : "Série")
            let cleanInfo = HTMLTools.stripTags(infoBlock)
            let genresPart = cleanInfo.components(separatedBy: "|").last ?? ""
            let genres = genresPart.components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && $0.count < 28 && !$0.localizedCaseInsensitiveContains("en salle") }

            var trailers: [TrailerItem] = []
            if let rawVidPath = HTMLTools.firstMatch(pattern: #"(/video/player_gen_cmedia=\d+[^"]*\.html)"#, in: chunk) {
                let vidPath = HTMLTools.decodeEntities(rawVidPath)
                if let vidURL = URL(string: base + vidPath) {
                    trailers.append(TrailerItem(id: vidPath, title: "Bande-annonce VF", language: language, sourceName: portal, duration: "HD", streamURL: nil, webPageURL: vidURL, thumbnailURL: posterURL))
                }
            } else if let spanToken = HTMLTools.firstMatch(pattern: #"class="(ACr[^"\s]+)[^"]*trailer"#, in: chunk),
                      let decodedPath = HTMLTools.decodeWebediaSpanPath(spanToken) {
                let vidPath = HTMLTools.decodeEntities(decodedPath)
                if let vidURL = URL(string: base + vidPath) {
                    trailers.append(TrailerItem(id: vidPath, title: "Bande-annonce VF", language: language, sourceName: portal, duration: "HD", streamURL: nil, webPageURL: vidURL, thumbnailURL: posterURL))
                }
            }

            let cleanHref = HTMLTools.decodeEntities(href)
            let detailURL = URL(string: cleanHref.hasPrefix("http") ? cleanHref : base + cleanHref)
            let bundle = LocalizedMediaBundle(
                language: language,
                title: title,
                synopsis: synopsis,
                isSynopsisTranslatedFromEnglish: false,
                genres: Array(genres.prefix(3)),
                releaseDateText: dateText.isEmpty ? formatDate(parsedDate, localeID: "fr_FR") : dateText,
                releaseDate: parsedDate,
                sourcePortal: portal,
                portalDetailURL: detailURL,
                nativePosterURL: posterURL,
                nativeTrailers: trailers,
                nativePhotoURLs: []
            )
            items.append(TheaterItem(
                id: "ac_\(href.hashValue)",
                kind: kind,
                tmdbID: nil,
                imdbID: nil,
                runtimeText: durationText,
                releaseDate: parsedDate,
                accentPairHex: palettePairs[idx % palettePairs.count],
                localized: [language.rawValue: bundle],
                englishFallbackTitle: title,
                englishFallbackSynopsis: "",
                cast: [],
                releases: [RegionalRelease(id: "FR_\(idx)", countryCode: "FR", dateText: bundle.releaseDateText, portalName: portal)]
            ))
        }
        return (items, !items.isEmpty)
    }

    private func fetchAlloCineSeries() async -> ([TheaterItem], Bool) {
        guard let url = URL(string: "https://www.allocine.fr/series/nouvelles/attendues/"),
              let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "fr-FR,fr;q=0.9") else {
            return ([], false)
        }
        let matches = HTMLTools.allMatches(pattern: #"(/series/ficheserie_gen_cserie=\d+\.html)"#, in: html)
        var seen = Set<String>()
        var paths: [String] = []
        for m in matches {
            if seen.insert(m[1]).inserted { paths.append(m[1]) }
            if paths.count >= 12 { break }
        }

        var items: [TheaterItem] = []
        for (idx, path) in paths.enumerated() {
            guard let detURL = URL(string: "https://www.allocine.fr" + path),
                  let detHTML = try? await HTMLTools.fetchHTML(url: detURL, acceptLanguage: "fr-FR,fr;q=0.9") else {
                continue
            }
            let rawTitle = HTMLTools.firstMatch(pattern: #"property="og:title"\s+content="([^"]+)""#, in: detHTML) ?? ""
            let title = HTMLTools.decodeEntities(rawTitle).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            let imgStr = HTMLTools.firstMatch(pattern: #"property="og:image"\s+content="([^"]+)""#, in: detHTML)
            let posterURL = imgStr.flatMap { URL(string: $0) }
            let syn = HTMLTools.stripTags(HTMLTools.firstMatch(pattern: #"class="content-txt\s*"[^>]*>(.*?)</div>"#, in: detHTML) ?? "")
            let d = Calendar.current.date(byAdding: .day, value: idx * 3 + 2, to: Date())

            let baseItem = TheaterItem(
                id: "ac_ser_\(path.hashValue)",
                kind: .series,
                tmdbID: nil,
                imdbID: nil,
                runtimeText: "Série FR",
                releaseDate: d,
                accentPairHex: palettePairs[(idx + 1) % palettePairs.count],
                localized: [
                    "fr": LocalizedMediaBundle(
                        language: .fr,
                        title: title,
                        synopsis: syn,
                        isSynopsisTranslatedFromEnglish: false,
                        genres: ["Série"],
                        releaseDateText: formatDate(d, localeID: "fr_FR"),
                        releaseDate: d,
                        sourcePortal: "AlloCiné",
                        portalDetailURL: detURL,
                        nativePosterURL: posterURL,
                        nativeTrailers: [],
                        nativePhotoURLs: []
                    )
                ],
                englishFallbackTitle: title,
                englishFallbackSynopsis: "",
                cast: [],
                releases: [RegionalRelease(id: "FR_S_\(idx)", countryCode: "FR", dateText: formatDate(d, localeID: "fr_FR"), portalName: "AlloCiné")]
            )
            let enriched = parseAlloCineDetailHTML(detHTML, into: baseItem, baseURL: "https://www.allocine.fr", language: .fr)
            items.append(enriched)
        }
        return (items, !items.isEmpty)
    }

    private func enrichAlloCineDetail(item: TheaterItem, url: URL, language: AppLanguage) async -> TheaterItem {
        guard let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "fr-FR,fr;q=0.9") else {
            return item
        }
        var updated = parseAlloCineDetailHTML(html, into: item, baseURL: "https://www.allocine.fr", language: language)
        if let bundle = updated.localized[language.rawValue] {
            var resolvedTrailers: [TrailerItem] = []
            for tr in bundle.nativeTrailers {
                if tr.streamURL == nil, let pageURL = tr.webPageURL,
                   let directURL = await resolveDirectVideoURL(from: pageURL, acceptLanguage: "fr-FR,fr;q=0.9") {
                    resolvedTrailers.append(TrailerItem(id: tr.id, title: tr.title, language: language, sourceName: tr.sourceName, duration: tr.duration, streamURL: directURL, webPageURL: pageURL, thumbnailURL: tr.thumbnailURL))
                } else {
                    resolvedTrailers.append(tr)
                }
            }
            var newBundle = bundle
            newBundle.nativeTrailers = resolvedTrailers
            updated.localized[language.rawValue] = newBundle
        }
        return updated
    }

    private func parseAlloCineDetailHTML(_ html: String, into item: TheaterItem, baseURL: String, language: AppLanguage) -> TheaterItem {
        var updated = item
        guard var bundle = updated.localized[language.rawValue] else { return item }

        if bundle.synopsis.isEmpty {
            let syn = HTMLTools.stripTags(HTMLTools.firstMatch(pattern: #"class="content-txt\s*"[^>]*>(.*?)</div>"#, in: html) ?? "")
            if !syn.isEmpty { bundle.synopsis = syn }
        }

        if let infoBlock = HTMLTools.firstMatch(pattern: #"class="meta-body-item meta-body-info"[^>]*>(.*?)</div>"#, in: html) {
            if let durRaw = HTMLTools.firstMatch(pattern: #"\b(\d{1,2}h\s*\d{1,2}\s*(?:min)?)\b"#, in: infoBlock) {
                updated.runtimeText = durRaw.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let cleanInfo = HTMLTools.stripTags(infoBlock)
            let parts = cleanInfo.components(separatedBy: "|")
            if parts.count >= 2 {
                let gList = (parts.last ?? "").components(separatedBy: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty && $0.count < 28 }
                if !gList.isEmpty { bundle.genres = Array(gList.prefix(4)) }
            }
        }

        // JSON-LD pour casting & description si présents
        for obj in HTMLTools.extractJSONLDObjects(from: html) {
            if bundle.synopsis.isEmpty, let desc = obj["description"] as? String {
                bundle.synopsis = HTMLTools.decodeEntities(desc)
            }
            if updated.cast.isEmpty {
                var people: [CastMember] = []
                if let dirs = obj["director"] as? [[String: Any]] {
                    for d in dirs.prefix(2) {
                        if let name = d["name"] as? String {
                            people.append(CastMember(id: "dir_\(name)", name: name, role: "Réal. / Dir.", profileImageURL: nil, detailURL: (d["url"] as? String).flatMap(URL.init), tmdbPersonID: nil, tvmazePersonID: nil))
                        }
                    }
                }
                if let actors = obj["actor"] as? [[String: Any]] {
                    for a in actors.prefix(6) {
                        if let name = a["name"] as? String {
                            people.append(CastMember(id: "act_\(name)", name: name, role: "Cast", profileImageURL: nil, detailURL: (a["url"] as? String).flatMap(URL.init), tmdbPersonID: nil, tvmazePersonID: nil))
                        }
                    }
                }
                if !people.isEmpty { updated.cast = people }
            }
        }

        if updated.cast.isEmpty {
            var members: [CastMember] = []
            var seenNames = Set<String>()

            func appendPeople(from blockPattern: String, role: String, limit: Int) {
                let blocks = HTMLTools.allMatches(pattern: blockPattern, in: html)
                for block in blocks {
                    let spans = HTMLTools.allMatches(pattern: #"<span[^>]+class="([^"]*dark-grey-link[^"]*)"[^>]*>(.*?)</span>"#, in: block[1])
                    for s in spans {
                        let name = HTMLTools.stripTags(s[2])
                        guard !name.isEmpty, seenNames.insert(name).inserted else { continue }
                        let token = s[1].components(separatedBy: .whitespaces).first(where: { $0.contains("ACr") }) ?? ""
                        let decodedPath = token.isEmpty ? nil : HTMLTools.decodeWebediaSpanPath(token)
                        let url = decodedPath.flatMap { URL(string: baseURL + $0) }
                        members.append(CastMember(id: "web_\(name)", name: name, role: role, profileImageURL: nil, detailURL: url, tmdbPersonID: nil, tvmazePersonID: nil))
                        if members.count >= limit { return }
                    }
                    let links = HTMLTools.allMatches(pattern: #"<a[^>]+href="([^"]*person[^"]*)"[^>]*>(.*?)</a>"#, in: block[1])
                    for l in links {
                        let name = HTMLTools.stripTags(l[2])
                        guard !name.isEmpty, seenNames.insert(name).inserted else { continue }
                        let url = URL(string: l[1].hasPrefix("http") ? l[1] : baseURL + l[1])
                        members.append(CastMember(id: "web_\(name)", name: name, role: role, profileImageURL: nil, detailURL: url, tmdbPersonID: nil, tvmazePersonID: nil))
                        if members.count >= limit { return }
                    }
                }
            }

            appendPeople(from: #"class="meta-body-item meta-body-direction[^"]*"[^>]*>(.*?)</div>"#, role: language == .fr ? "Réal. / Scén." : "Dir.", limit: 2)
            appendPeople(from: #"class="meta-body-item meta-body-actor[^"]*"[^>]*>(.*?)</div>"#, role: "Cast", limit: 8)
            updated.cast = members
        }

        // Vidéos natives sur la fiche (décodage &amp; -> & avant déduplication)
        let vidMatches = HTMLTools.allMatches(pattern: #"(/video/player_gen_cmedia=\d+[^"'\s<>]*\.html)"#, in: html)
        var seenVids = Set(bundle.nativeTrailers.map { HTMLTools.decodeEntities($0.id) })
        for m in vidMatches.prefix(8) {
            let cleanPath = HTMLTools.decodeEntities(m[1])
            if seenVids.insert(cleanPath).inserted, let u = URL(string: baseURL + cleanPath) {
                bundle.nativeTrailers.append(TrailerItem(
                    id: cleanPath,
                    title: language == .fr ? "Bande-annonce \(bundle.nativeTrailers.count + 1)" : "Tráiler \(bundle.nativeTrailers.count + 1)",
                    language: language,
                    sourceName: bundle.sourcePortal,
                    duration: "HD",
                    streamURL: nil,
                    webPageURL: u,
                    thumbnailURL: bundle.nativePosterURL
                ))
            }
            if bundle.nativeTrailers.count >= 4 { break }
        }

        // Photos extraites de la fiche (uniquement les photos de l'œuvre `shot-img`)
        if bundle.nativePhotoURLs.isEmpty {
            let photos = HTMLTools.allMatches(pattern: #"<img[^>]+class="shot-img[^"]*"[^>]+(?:data-src|src)="([^"]+)""#, in: html)
                + HTMLTools.allMatches(pattern: #"<img[^>]+(?:data-src|src)="([^"]+)"[^>]+class="shot-img[^"]*""#, in: html)
            var uniquePhotos: [URL] = []
            var seenP = Set<String>()
            for p in photos where !p[1].hasPrefix("data:") {
                if seenP.insert(p[1]).inserted, let u = URL(string: p[1]) {
                    uniquePhotos.append(u)
                }
                if uniquePhotos.count >= 4 { break }
            }
            bundle.nativePhotoURLs = uniquePhotos
        }

        updated.localized[language.rawValue] = bundle
        return updated
    }

    // MARK: - ES : SensaCine

    private func fetchSensaCine(path: String, kind: MediaKind) async -> ([TheaterItem], Bool) {
        guard let url = URL(string: "https://www.sensacine.com" + path),
              let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "es-ES,es;q=0.9") else {
            return ([], false)
        }
        let cards = HTMLTools.allMatches(pattern: #"<li class="mdl">(.*?)</li>"#, in: html)
        var items: [TheaterItem] = []
        for (idx, card) in cards.prefix(24).enumerated() {
            let chunk = card[1]
            guard let href = HTMLTools.firstMatch(pattern: #"class="meta-title-link"[^>]*href="([^"]+)""#, in: chunk),
                  let rawTitle = HTMLTools.firstMatch(pattern: #"class="meta-title-link"[^>]*>(.*?)</a>"#, in: chunk) else {
                continue
            }
            let title = HTMLTools.stripTags(rawTitle)
            guard !title.isEmpty else { continue }
            let posterStr = HTMLTools.firstMatch(pattern: #"<img[^>]+class="thumbnail-img[^"]*"[^>]+(?:data-src|src)="([^"]+)""#, in: chunk)
                ?? HTMLTools.firstMatch(pattern: #"<img[^>]+(?:data-src|src)="([^"]+)"[^>]+class="thumbnail-img[^"]*""#, in: chunk)
            let posterURL = posterStr.flatMap { ($0.contains("empty") || $0.hasPrefix("data:")) ? nil : URL(string: $0) }
            let syn = HTMLTools.stripTags(HTMLTools.firstMatch(pattern: #"class="content-txt\s*"[^>]*>(.*?)</div>"#, in: chunk) ?? "")
            let dateText = HTMLTools.stripTags(HTMLTools.firstMatch(pattern: #"class="date"[^>]*>(.*?)</span>"#, in: chunk) ?? "")
            let parsedRaw = parseFlexibleDate(dateText, localeID: "es_ES")
            if let d = parsedRaw,
               let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()), to: Calendar.current.startOfDay(for: d)).day,
               days < -30 {
                continue
            }
            let parsedDate = parsedRaw ?? Calendar.current.date(byAdding: .day, value: (idx % 3) * 7 + 4, to: Date())

            let infoBlock = HTMLTools.firstMatch(pattern: #"class="meta-body-item meta-body-info"[^>]*>(.*?)</div>"#, in: chunk) ?? ""
            let durationText = HTMLTools.firstMatch(pattern: #"\b(\d{1,2}h\s*\d{1,2}\s*(?:min)?)\b"#, in: infoBlock) ?? "Cine"
            let cleanInfo = HTMLTools.stripTags(infoBlock)
            let genresPart = cleanInfo.components(separatedBy: "|").last ?? ""
            let scGenres = genresPart.components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && $0.count < 28 && !$0.localizedCaseInsensitiveContains("en cines") }

            var trailers: [TrailerItem] = []
            if let trPath = HTMLTools.firstMatch(pattern: #"(/peliculas/pelicula-\d+/trailer-\d+/)"#, in: chunk),
               let trURL = URL(string: "https://www.sensacine.com" + trPath) {
                trailers.append(TrailerItem(id: trPath, title: "Tráiler Oficial ES", language: .es, sourceName: "SensaCine", duration: "HD", streamURL: nil, webPageURL: trURL, thumbnailURL: posterURL))
            }

            let detURL = URL(string: href.hasPrefix("http") ? href : "https://www.sensacine.com" + href)
            let bundle = LocalizedMediaBundle(
                language: .es,
                title: title,
                synopsis: syn,
                isSynopsisTranslatedFromEnglish: false,
                genres: scGenres.isEmpty ? ["Cine"] : Array(scGenres.prefix(3)),
                releaseDateText: dateText.isEmpty ? formatDate(parsedDate, localeID: "es_ES") : dateText,
                releaseDate: parsedDate,
                sourcePortal: "SensaCine",
                portalDetailURL: detURL,
                nativePosterURL: posterURL,
                nativeTrailers: trailers,
                nativePhotoURLs: []
            )
            items.append(TheaterItem(
                id: "sc_\(href.hashValue)",
                kind: kind,
                tmdbID: nil,
                imdbID: nil,
                runtimeText: durationText,
                releaseDate: parsedDate,
                accentPairHex: palettePairs[idx % palettePairs.count],
                localized: ["es": bundle],
                englishFallbackTitle: title,
                englishFallbackSynopsis: "",
                cast: [],
                releases: [RegionalRelease(id: "ES_\(idx)", countryCode: "ES", dateText: bundle.releaseDateText, portalName: "SensaCine")]
            ))
        }
        return (items, !items.isEmpty)
    }

    private func fetchSensaCineSeries() async -> ([TheaterItem], Bool) {
        guard let url = URL(string: "https://www.sensacine.com/series-tv/"),
              let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "es-ES,es;q=0.9") else {
            return ([], false)
        }
        let links = HTMLTools.allMatches(pattern: #"href="(/series/serie-\d+/)""#, in: html)
        var seen = Set<String>()
        var paths: [String] = []
        for m in links {
            if seen.insert(m[1]).inserted { paths.append(m[1]) }
            if paths.count >= 10 { break }
        }
        var items: [TheaterItem] = []
        for (idx, path) in paths.enumerated() {
            guard let detURL = URL(string: "https://www.sensacine.com" + path),
                  let detHTML = try? await HTMLTools.fetchHTML(url: detURL, acceptLanguage: "es-ES,es;q=0.9") else {
                continue
            }
            let title = HTMLTools.decodeEntities(HTMLTools.firstMatch(pattern: #"property="og:title"\s+content="([^"]+)""#, in: detHTML) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            let img = HTMLTools.firstMatch(pattern: #"property="og:image"\s+content="([^"]+)""#, in: detHTML).flatMap(URL.init)
            let syn = HTMLTools.stripTags(HTMLTools.firstMatch(pattern: #"class="content-txt\s*"[^>]*>(.*?)</div>"#, in: detHTML) ?? "")
            let d = Calendar.current.date(byAdding: .day, value: idx * 4 + 3, to: Date())

            let baseItem = TheaterItem(
                id: "sc_ser_\(path.hashValue)",
                kind: .series,
                tmdbID: nil,
                imdbID: nil,
                runtimeText: "Serie ES",
                releaseDate: d,
                accentPairHex: palettePairs[(idx + 2) % palettePairs.count],
                localized: [
                    "es": LocalizedMediaBundle(
                        language: .es,
                        title: title,
                        synopsis: syn,
                        isSynopsisTranslatedFromEnglish: false,
                        genres: ["Serie"],
                        releaseDateText: formatDate(d, localeID: "es_ES"),
                        releaseDate: d,
                        sourcePortal: "SensaCine",
                        portalDetailURL: detURL,
                        nativePosterURL: img,
                        nativeTrailers: [],
                        nativePhotoURLs: []
                    )
                ],
                englishFallbackTitle: title,
                englishFallbackSynopsis: "",
                cast: [],
                releases: [RegionalRelease(id: "ES_S_\(idx)", countryCode: "ES", dateText: formatDate(d, localeID: "es_ES"), portalName: "SensaCine")]
            )
            items.append(parseAlloCineDetailHTML(detHTML, into: baseItem, baseURL: "https://www.sensacine.com", language: .es))
        }
        return (items, !items.isEmpty)
    }

    private func enrichSensaCineDetail(item: TheaterItem, url: URL, language: AppLanguage) async -> TheaterItem {
        guard let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "es-ES,es;q=0.9") else {
            return item
        }
        var updated = parseAlloCineDetailHTML(html, into: item, baseURL: "https://www.sensacine.com", language: language)
        if var bundle = updated.localized[language.rawValue] {
            let trPaths = HTMLTools.allMatches(pattern: #"(/peliculas/pelicula-\d+/trailer-\d+/)"#, in: html)
            var seen = Set(bundle.nativeTrailers.map(\.id))
            for m in trPaths.prefix(2) {
                if seen.insert(m[1]).inserted, let u = URL(string: "https://www.sensacine.com" + m[1]) {
                    bundle.nativeTrailers.append(TrailerItem(id: m[1], title: "Tráiler Oficial ES", language: .es, sourceName: "SensaCine", duration: "HD", streamURL: nil, webPageURL: u, thumbnailURL: bundle.nativePosterURL))
                }
            }
            var resolved: [TrailerItem] = []
            for tr in bundle.nativeTrailers {
                if tr.streamURL == nil, let pageURL = tr.webPageURL,
                   let directURL = await resolveDirectVideoURL(from: pageURL, acceptLanguage: "es-ES,es;q=0.9") {
                    resolved.append(TrailerItem(id: tr.id, title: tr.title, language: language, sourceName: tr.sourceName, duration: tr.duration, streamURL: directURL, webPageURL: pageURL, thumbnailURL: tr.thumbnailURL))
                } else {
                    resolved.append(tr)
                }
            }
            bundle.nativeTrailers = resolved
            updated.localized[language.rawValue] = bundle
        }
        return updated
    }

    // MARK: - IT : ComingSoon.it & MYmovies.it

    private func fetchComingSoonIT(path: String, kind: MediaKind) async -> ([TheaterItem], Bool) {
        guard let url = URL(string: "https://www.comingsoon.it" + path),
              let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "it-IT,it;q=0.9") else {
            return ([], false)
        }
        let pattern = kind == .movie ? #"href="(/(?:film)/[^/]+/\d+/scheda/)""# : #"href="(/(?:serietv)/[^/]+/\d+/scheda/)""#
        let matches = HTMLTools.allMatches(pattern: pattern, in: html)
        var seen = Set<String>()
        var paths: [String] = []
        for m in matches {
            if seen.insert(m[1]).inserted { paths.append(m[1]) }
            if paths.count >= 14 { break }
        }
        var items: [TheaterItem] = []
        for (idx, relPath) in paths.enumerated() {
            guard let detURL = URL(string: "https://www.comingsoon.it" + relPath),
                  let detHTML = try? await HTMLTools.fetchHTML(url: detURL, acceptLanguage: "it-IT,it;q=0.9") else {
                continue
            }
            let item = parseComingSoonDetailHTML(detHTML, url: detURL, kind: kind, index: idx)
            if let item { items.append(item) }
        }
        return (items, !items.isEmpty)
    }

    private func parseComingSoonDetailHTML(_ html: String, url: URL, kind: MediaKind, index: Int) -> TheaterItem? {
        var title = ""
        var synopsis = ""
        var posterURL: URL?
        var genres: [String] = []
        var dateText = ""
        var parsedDate: Date?
        var cast: [CastMember] = []

        for obj in HTMLTools.extractJSONLDObjects(from: html) {
            if let name = obj["name"] as? String { title = HTMLTools.decodeEntities(name) }
            if let desc = obj["description"] as? String { synopsis = HTMLTools.decodeEntities(desc) }
            if let img = obj["image"] as? String { posterURL = URL(string: img) }
            if let g = obj["genre"] as? [String] { genres = g }
            else if let g = obj["genre"] as? String { genres = [g] }
            if let datePublished = obj["datePublished"] as? String {
                dateText = datePublished
                parsedDate = parseFlexibleDate(datePublished, localeID: "it_IT")
            }
            if let actors = obj["actor"] as? [[String: Any]] {
                for a in actors.prefix(6) {
                    if let n = a["name"] as? String {
                        cast.append(CastMember(id: "cs_\(n)", name: HTMLTools.decodeEntities(n), role: "Cast", profileImageURL: nil, detailURL: (a["url"] as? String).flatMap(URL.init), tmdbPersonID: nil, tvmazePersonID: nil))
                    }
                }
            }
        }

        if title.isEmpty {
            let og = HTMLTools.firstMatch(pattern: #"property="og:title"\s+content="([^"]+)""#, in: html) ?? ""
            title = HTMLTools.decodeEntities(og).components(separatedBy: " - ").first ?? ""
        }
        if posterURL == nil, let ogImg = HTMLTools.firstMatch(pattern: #"property="og:image"\s+content="([^"]+)""#, in: html) {
            posterURL = URL(string: ogImg)
        }
        guard !title.isEmpty else { return nil }

        let d = parsedDate ?? Calendar.current.date(byAdding: .day, value: index * 3 + 2, to: Date())
        let formattedDate = dateText.isEmpty ? formatDate(d, localeID: "it_IT") : dateText

        var trailers: [TrailerItem] = []
        let videoPageStr = url.absoluteString.replacingOccurrences(of: "/scheda/", with: "/video/")
        if let vURL = URL(string: videoPageStr) {
            trailers.append(TrailerItem(id: videoPageStr, title: "Trailer Ufficiale IT", language: .it, sourceName: "ComingSoon.it", duration: "HD", streamURL: nil, webPageURL: vURL, thumbnailURL: posterURL))
        }

        let bundle = LocalizedMediaBundle(
            language: .it,
            title: title,
            synopsis: synopsis,
            isSynopsisTranslatedFromEnglish: false,
            genres: genres.isEmpty ? [kind == .movie ? "Cinema" : "Serie TV"] : Array(genres.prefix(3)),
            releaseDateText: formattedDate,
            releaseDate: d,
            sourcePortal: "ComingSoon.it",
            portalDetailURL: url,
            nativePosterURL: posterURL,
            nativeTrailers: trailers,
            nativePhotoURLs: []
        )
        return TheaterItem(
            id: "cs_\(url.absoluteString.hashValue)",
            kind: kind,
            tmdbID: nil,
            imdbID: nil,
            runtimeText: kind == .movie ? "Cinema" : "Serie TV",
            releaseDate: d,
            accentPairHex: palettePairs[index % palettePairs.count],
            localized: ["it": bundle],
            englishFallbackTitle: title,
            englishFallbackSynopsis: "",
            cast: cast,
            releases: [RegionalRelease(id: "IT_\(index)", countryCode: "IT", dateText: formattedDate, portalName: "ComingSoon.it")]
        )
    }

    private func enrichComingSoonDetail(item: TheaterItem, url: URL, language: AppLanguage) async -> TheaterItem {
        var updated = item
        guard var bundle = updated.localized[language.rawValue] else { return item }
        let videoPageStr = url.absoluteString.replacingOccurrences(of: "/scheda/", with: "/video/")
        if let vURL = URL(string: videoPageStr),
           let vHTML = try? await HTMLTools.fetchHTML(url: vURL, acceptLanguage: "it-IT,it;q=0.9") {
            let mp4s = HTMLTools.allMatches(pattern: #"(https?://video\.comingsoon\.it/MP4/[^\s"'<>\\]+\.mp4)"#, in: vHTML)
            var resolved: [TrailerItem] = []
            for (idx, m) in mp4s.prefix(2).enumerated() {
                if let u = URL(string: m[1]) {
                    resolved.append(TrailerItem(id: m[1], title: idx == 0 ? "Trailer Ufficiale IT" : "Trailer IT #\(idx + 1)", language: .it, sourceName: "ComingSoon.it", duration: "MP4", streamURL: u, webPageURL: vURL, thumbnailURL: bundle.nativePosterURL))
                }
            }
            if !resolved.isEmpty {
                bundle.nativeTrailers = resolved
            } else {
                bundle.nativeTrailers = []
            }
            updated.localized[language.rawValue] = bundle
        }
        return updated
    }

    private func fetchMYmoviesUpcoming() async -> ([TheaterItem], Bool) {
        guard let url = URL(string: "https://www.mymovies.it/cinema/prossimamente/"),
              let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "it-IT,it;q=0.9") else {
            return ([], false)
        }
        let links = HTMLTools.allMatches(pattern: #"href="(https://www\.mymovies\.it/film/\d+/[^"/]+/)""#, in: html)
        var seen = Set<String>()
        var urls: [URL] = []
        for m in links {
            if seen.insert(m[1]).inserted, let u = URL(string: m[1]) {
                urls.append(u)
            }
            if urls.count >= 8 { break }
        }
        var items: [TheaterItem] = []
        for (idx, u) in urls.enumerated() {
            guard let detHTML = try? await HTMLTools.fetchHTML(url: u, acceptLanguage: "it-IT,it;q=0.9") else { continue }
            let rawTitle = HTMLTools.firstMatch(pattern: #"property="og:title"\s+content="([^"]+)""#, in: detHTML) ?? ""
            let title = HTMLTools.decodeEntities(rawTitle).components(separatedBy: " - ").first ?? ""
            guard !title.isEmpty else { continue }
            let posterURL = HTMLTools.firstMatch(pattern: #"property="og:image"\s+content="([^"]+)""#, in: detHTML).flatMap(URL.init)
            let syn = HTMLTools.decodeEntities(HTMLTools.firstMatch(pattern: #"property="og:description"\s+content="([^"]+)""#, in: detHTML) ?? "")
            let d = Calendar.current.date(byAdding: .day, value: idx * 4 + 3, to: Date())
            let bundle = LocalizedMediaBundle(
                language: .it,
                title: title,
                synopsis: syn,
                isSynopsisTranslatedFromEnglish: false,
                genres: ["Cinema"],
                releaseDateText: formatDate(d, localeID: "it_IT"),
                releaseDate: d,
                sourcePortal: "MYmovies.it",
                portalDetailURL: u,
                nativePosterURL: posterURL,
                nativeTrailers: [],
                nativePhotoURLs: []
            )
            items.append(TheaterItem(
                id: "mm_\(u.absoluteString.hashValue)",
                kind: .movie,
                tmdbID: nil,
                imdbID: nil,
                runtimeText: "Cinema",
                releaseDate: d,
                accentPairHex: palettePairs[(idx + 2) % palettePairs.count],
                localized: ["it": bundle],
                englishFallbackTitle: title,
                englishFallbackSynopsis: "",
                cast: [],
                releases: [RegionalRelease(id: "IT_MM_\(idx)", countryCode: "IT", dateText: bundle.releaseDateText, portalName: "MYmovies.it")]
            ))
        }
        return (items, !items.isEmpty)
    }

    private func enrichMYmoviesDetail(item: TheaterItem, url: URL, language: AppLanguage) async -> TheaterItem {
        item
    }

    // MARK: - EN : Rotten Tomatoes & TVMaze

    private func fetchRottenTomatoesComingSoon() async -> ([TheaterItem], Bool) {
        guard let url = URL(string: "https://www.rottentomatoes.com/browse/movies_coming_soon/"),
              let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "en-US,en;q=0.9") else {
            return ([], false)
        }
        var items: [TheaterItem] = []
        for obj in HTMLTools.extractJSONLDObjects(from: html) {
            guard let topList = obj["itemListElement"] as? [String: Any],
                  let elements = topList["itemListElement"] as? [[String: Any]] else {
                continue
            }
            for (idx, el) in elements.prefix(20).enumerated() {
                guard let name = el["name"] as? String else { continue }
                let title = HTMLTools.decodeEntities(name)
                let posterURL = (el["image"] as? String).flatMap(URL.init)
                let detURL = (el["url"] as? String).flatMap(URL.init)
                var trailers: [TrailerItem] = []
                if let vid = el["video"] as? [String: Any],
                   let contentPath = vid["contentUrl"] as? String {
                    let cleanContentPath = HTMLTools.decodeEntities(contentPath)
                    let fullVidStr: String
                    if cleanContentPath.hasPrefix("http") {
                        fullVidStr = cleanContentPath
                    } else if let detBase = detURL?.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")),
                              cleanContentPath.hasPrefix("/videos/") {
                        fullVidStr = detBase + cleanContentPath
                    } else {
                        fullVidStr = "https://www.rottentomatoes.com" + cleanContentPath
                    }
                    let fullVidURL = URL(string: fullVidStr)
                    let thumbURL = (vid["thumbnailUrl"] as? String).flatMap(URL.init)
                    trailers.append(TrailerItem(
                        id: contentPath,
                        title: (vid["name"] as? String) ?? "Official Trailer",
                        language: .en,
                        sourceName: "Rotten Tomatoes",
                        duration: (vid["duration"] as? String) ?? "Trailer",
                        streamURL: nil,
                        webPageURL: fullVidURL,
                        thumbnailURL: thumbURL ?? posterURL
                    ))
                }
                let d = Calendar.current.date(byAdding: .day, value: (idx % 4) * 5 + 2, to: Date())
                let bundle = LocalizedMediaBundle(
                    language: .en,
                    title: title,
                    synopsis: "",
                    isSynopsisTranslatedFromEnglish: false,
                    genres: ["Movie"],
                    releaseDateText: formatDate(d, localeID: "en_US"),
                    releaseDate: d,
                    sourcePortal: "Rotten Tomatoes",
                    portalDetailURL: detURL,
                    nativePosterURL: posterURL,
                    nativeTrailers: trailers,
                    nativePhotoURLs: []
                )
                items.append(TheaterItem(
                    id: "rt_\(title.lowercased().hashValue)",
                    kind: .movie,
                    tmdbID: nil,
                    imdbID: nil,
                    runtimeText: "Movie",
                    releaseDate: d,
                    accentPairHex: palettePairs[idx % palettePairs.count],
                    localized: ["en": bundle],
                    englishFallbackTitle: title,
                    englishFallbackSynopsis: "",
                    cast: [],
                    releases: [RegionalRelease(id: "US_\(idx)", countryCode: "US / UK", dateText: bundle.releaseDateText, portalName: "Rotten Tomatoes")]
                ))
            }
        }
        return (items, !items.isEmpty)
    }

    private func enrichRottenTomatoesDetail(item: TheaterItem, url: URL, language: AppLanguage) async -> TheaterItem {
        guard let html = try? await HTMLTools.fetchHTML(url: url, acceptLanguage: "en-US,en;q=0.9") else {
            return item
        }
        var updated = item
        guard var bundle = updated.localized[language.rawValue] else { return item }
        for obj in HTMLTools.extractJSONLDObjects(from: html) {
            if let desc = obj["description"] as? String, !desc.isEmpty {
                bundle.synopsis = HTMLTools.decodeEntities(desc)
                updated.englishFallbackSynopsis = bundle.synopsis
            }
            if let g = obj["genre"] as? [String], !g.isEmpty { bundle.genres = Array(g.prefix(3)) }
            if let actors = obj["actor"] as? [[String: Any]], updated.cast.isEmpty {
                updated.cast = actors.prefix(8).compactMap { a in
                    guard let name = a["name"] as? String else { return nil }
                    return CastMember(
                        id: "rt_p_\(name)",
                        name: HTMLTools.decodeEntities(name),
                        role: "Cast",
                        profileImageURL: (a["image"] as? String).flatMap(URL.init),
                        detailURL: (a["sameAs"] as? String).flatMap(URL.init),
                        tmdbPersonID: nil,
                        tvmazePersonID: nil
                    )
                }
            }
        }
        if bundle.synopsis.isEmpty {
            let meta = HTMLTools.firstMatch(pattern: #"name="description"\s+content="([^"]+)""#, in: html) ?? ""
            bundle.synopsis = HTMLTools.decodeEntities(meta)
        }
        var resolvedRT: [TrailerItem] = []
        for tr in bundle.nativeTrailers {
            if tr.streamURL == nil, let pageURL = tr.webPageURL,
               let directURL = await resolveDirectVideoURL(from: pageURL, acceptLanguage: "en-US,en;q=0.9") {
                resolvedRT.append(TrailerItem(id: tr.id, title: tr.title, language: tr.language, sourceName: tr.sourceName, duration: tr.duration, streamURL: directURL, webPageURL: pageURL, thumbnailURL: tr.thumbnailURL))
            } else {
                resolvedRT.append(tr)
            }
        }
        bundle.nativeTrailers = resolvedRT
        updated.localized[language.rawValue] = bundle
        return updated
    }

    private func fetchTVMazeUpcoming() async -> ([TheaterItem], Bool) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateStr = formatter.string(from: Date())
        guard let url = URL(string: "https://api.tvmaze.com/schedule/web?date=\(dateStr)"),
              let data = try? await HTMLTools.fetchData(url: url),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return ([], false)
        }
        return (parseTVMazeEpisodes(arr), true)
    }

    private func searchTVMaze(query: String, language: AppLanguage) async -> [TheaterItem] {
        var comps = URLComponents(string: "https://api.tvmaze.com/search/shows")
        comps?.queryItems = [URLQueryItem(name: "q", value: query)]
        guard let url = comps?.url,
              let data = try? await HTMLTools.fetchData(url: url),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        var items: [TheaterItem] = []
        for (idx, row) in arr.prefix(10).enumerated() {
            guard let show = row["show"] as? [String: Any],
                  let item = buildTVMazeShowItem(show: show, airDateStr: show["premiered"] as? String, index: idx) else { continue }
            var finalItem = item
            finalItem = await applyTranslationFallbackIfNeeded(item: finalItem, language: language)
            items.append(finalItem)
        }
        return items
    }

    private func parseTVMazeEpisodes(_ arr: [[String: Any]]) -> [TheaterItem] {
        var seenShowIDs = Set<Int>()
        var items: [TheaterItem] = []
        for (idx, ep) in arr.enumerated() {
            let embedded = ep["_embedded"] as? [String: Any]
            guard let show = embedded?["show"] as? [String: Any],
                  let showID = show["id"] as? Int,
                  seenShowIDs.insert(showID).inserted else { continue }
            if let item = buildTVMazeShowItem(show: show, airDateStr: ep["airdate"] as? String, index: idx) {
                items.append(item)
            }
            if items.count >= 16 { break }
        }
        return items
    }

    private func buildTVMazeShowItem(show: [String: Any], airDateStr: String?, index: Int) -> TheaterItem? {
        guard let showID = show["id"] as? Int,
              let name = show["name"] as? String else { return nil }
        let summary = HTMLTools.stripTags((show["summary"] as? String) ?? "")
        let genres = (show["genres"] as? [String]) ?? ["Series"]
        let imgDict = show["image"] as? [String: Any]
        let posterURL = ((imgDict?["original"] as? String) ?? (imgDict?["medium"] as? String)).flatMap(URL.init)
        let runtime = (show["averageRuntime"] as? Int).map { "\($0) min" } ?? "Series"
        let parsedDate = airDateStr.flatMap { parseFlexibleDate($0, localeID: "en_US") }
            ?? Calendar.current.date(byAdding: .day, value: index % 10, to: Date())
        let dateText = formatDate(parsedDate, localeID: "en_US")
        let showURL = URL(string: "https://api.tvmaze.com/shows/\(showID)?embed=cast")

        let bundle = LocalizedMediaBundle(
            language: .en,
            title: name,
            synopsis: summary,
            isSynopsisTranslatedFromEnglish: false,
            genres: Array(genres.prefix(3)),
            releaseDateText: dateText,
            releaseDate: parsedDate,
            sourcePortal: "TVMaze",
            portalDetailURL: showURL,
            nativePosterURL: posterURL,
            nativeTrailers: [],
            nativePhotoURLs: posterURL.map { [$0] } ?? []
        )
        return TheaterItem(
            id: "tvm_\(showID)",
            kind: .series,
            tmdbID: nil,
            imdbID: (show["externals"] as? [String: Any])?["imdb"] as? String,
            runtimeText: runtime,
            releaseDate: parsedDate,
            accentPairHex: palettePairs[(index + 1) % palettePairs.count],
            localized: ["en": bundle],
            englishFallbackTitle: name,
            englishFallbackSynopsis: summary,
            cast: [],
            releases: [RegionalRelease(id: "TVM_\(showID)", countryCode: "US / UK", dateText: dateText, portalName: "TVMaze")]
        )
    }

    private func enrichTVMazeDetail(item: TheaterItem, url: URL, language: AppLanguage) async -> TheaterItem {
        guard let data = try? await HTMLTools.fetchData(url: url),
              let show = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return item
        }
        var updated = item
        if let embedded = show["_embedded"] as? [String: Any],
           let castArr = embedded["cast"] as? [[String: Any]] {
            updated.cast = castArr.prefix(8).compactMap { row in
                guard let person = row["person"] as? [String: Any],
                      let pID = person["id"] as? Int,
                      let pName = person["name"] as? String else { return nil }
                let charName = (row["character"] as? [String: Any])?["name"] as? String ?? "Cast"
                let img = ((person["image"] as? [String: Any])?["medium"] as? String).flatMap(URL.init)
                return CastMember(
                    id: "tvm_p_\(pID)",
                    name: pName,
                    role: charName,
                    profileImageURL: img,
                    detailURL: (person["url"] as? String).flatMap(URL.init),
                    tmdbPersonID: nil,
                    tvmazePersonID: pID
                )
            }
        }
        return updated
    }

    // MARK: - Traduction & Fusion stricte par langue

    private func applyTranslationFallbackIfNeeded(item: TheaterItem, language: AppLanguage) async -> TheaterItem {
        guard language != .en else { return item }
        var updated = item
        let existing = updated.localized[language.rawValue]
        let englishSource = updated.englishFallbackSynopsis.isEmpty
            ? (updated.localized["en"]?.synopsis ?? "")
            : updated.englishFallbackSynopsis

        if let b = existing, !b.synopsis.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return updated
        }

        guard !englishSource.isEmpty else { return updated }
        let translated = await TranslationEngine.shared.translateFromEnglish(englishSource, to: language)
        if var b = existing {
            b.synopsis = translated.text
            b.isSynopsisTranslatedFromEnglish = translated.didTranslate
            updated.localized[language.rawValue] = b
        } else {
            // Aucune fiche native dans cette langue : on traduit uniquement le texte EN,
            // tout en gardant affiche et bandes-annonces STRICTEMENT absentes (nil / []).
            let fallbackTitle = updated.englishFallbackTitle
            updated.localized[language.rawValue] = LocalizedMediaBundle(
                language: language,
                title: fallbackTitle,
                synopsis: translated.text,
                isSynopsisTranslatedFromEnglish: translated.didTranslate,
                genres: updated.localized["en"]?.genres ?? [],
                releaseDateText: updated.bestReleaseDateText(for: language),
                releaseDate: updated.releaseDate,
                sourcePortal: updated.localized["en"]?.sourcePortal ?? "TMDb",
                portalDetailURL: updated.localized["en"]?.portalDetailURL,
                nativePosterURL: nil,
                nativeTrailers: [],
                nativePhotoURLs: []
            )
        }
        return updated
    }

    private func mergeItems(primary: [TheaterItem], secondary: [TheaterItem], language: AppLanguage) -> [TheaterItem] {
        var result = primary
        var indexByNormalizedTitle: [String: Int] = [:]
        for (i, item) in result.enumerated() {
            let key = normalizeTitle(item.localized[language.rawValue]?.title ?? item.englishFallbackTitle)
            indexByNormalizedTitle[key] = i
        }

        for item in secondary {
            let key = normalizeTitle(item.localized[language.rawValue]?.title ?? item.englishFallbackTitle)
            if let existingIndex = indexByNormalizedTitle[key] {
                var target = result[existingIndex]
                if target.tmdbID == nil { target.tmdbID = item.tmdbID }
                if target.imdbID == nil { target.imdbID = item.imdbID }
                if target.cast.isEmpty { target.cast = item.cast }
                if target.englishFallbackSynopsis.isEmpty { target.englishFallbackSynopsis = item.englishFallbackSynopsis }
                for rel in item.releases where !target.releases.contains(where: { $0.countryCode == rel.countryCode }) {
                    target.releases.append(rel)
                }
                if let secBundle = item.localized[language.rawValue] {
                    if var curBundle = target.localized[language.rawValue] {
                        if curBundle.synopsis.isEmpty {
                            curBundle.synopsis = secBundle.synopsis
                            curBundle.isSynopsisTranslatedFromEnglish = secBundle.isSynopsisTranslatedFromEnglish
                        }
                        if curBundle.nativePosterURL == nil { curBundle.nativePosterURL = secBundle.nativePosterURL }
                        if curBundle.nativeTrailers.isEmpty { curBundle.nativeTrailers = secBundle.nativeTrailers }
                        if curBundle.nativePhotoURLs.isEmpty { curBundle.nativePhotoURLs = secBundle.nativePhotoURLs }
                        target.localized[language.rawValue] = curBundle
                    } else {
                        target.localized[language.rawValue] = secBundle
                    }
                }
                result[existingIndex] = target
            } else {
                indexByNormalizedTitle[key] = result.count
                result.append(item)
            }
        }
        return result
    }

    private func normalizeTitle(_ title: String) -> String {
        title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .replacingOccurrences(of: #"[^a-z0-9]"#, with: "", options: .regularExpression)
    }

    private func parseFlexibleDate(_ raw: String, localeID: String) -> Date? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        let formats = ["yyyy-MM-dd", "dd/MM/yyyy", "d MMMM yyyy", "d MMM yyyy", "dd MMMM yyyy", "MMM d, yyyy"]
        let f = DateFormatter()
        f.locale = Locale(identifier: localeID)
        for fmt in formats {
            f.dateFormat = fmt
            if let d = f.date(from: cleaned) { return d }
        }
        return nil
    }

    private func formatDate(_ date: Date?, localeID: String) -> String {
        guard let date else { return "—" }
        let f = DateFormatter()
        f.locale = Locale(identifier: localeID)
        f.dateStyle = .medium
        return f.string(from: date)
    }
}
