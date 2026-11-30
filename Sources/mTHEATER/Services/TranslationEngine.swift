import Foundation

actor TranslationEngine {
    static let shared = TranslationEngine()

    private var cache: [String: String] = [:]
    private let cacheURL: URL
    private let session: URLSession

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent(AppEdition.dataFolderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.cacheURL = dir.appendingPathComponent("translation_cache.json")

        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 10
        self.session = URLSession(configuration: cfg)

        if let data = try? Data(contentsOf: cacheURL),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            self.cache = decoded
        }
    }

    func translateFromEnglish(_ text: String, to target: AppLanguage) async -> (text: String, didTranslate: Bool) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, target != .en else {
            return (cleaned, false)
        }

        let key = "\(target.rawValue)|\(cleaned)"
        if let cached = cache[key], !cached.isEmpty {
            return (cached, true)
        }

        let chunks = splitIntoChunks(cleaned, maxLength: 420)
        var translatedChunks: [String] = []
        var anySuccess = false

        for chunk in chunks {
            if let translated = await requestMyMemory(chunk, target: target) {
                translatedChunks.append(translated)
                anySuccess = true
            } else {
                translatedChunks.append(chunk)
            }
        }

        let joined = translatedChunks.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if anySuccess, !joined.isEmpty {
            cache[key] = joined
            persistCache()
            return (joined, true)
        }
        return (cleaned, false)
    }

    private func requestMyMemory(_ chunk: String, target: AppLanguage) async -> String? {
        var comps = URLComponents(string: "https://api.mymemory.translated.net/get")
        comps?.queryItems = [
            URLQueryItem(name: "q", value: chunk),
            URLQueryItem(name: "langpair", value: "en|\(target.rawValue)")
        ]
        guard let url = comps?.url else { return nil }
        var req = URLRequest(url: url)
        req.setValue("mTHEATER/1.0 (macOS)", forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let responseData = json["responseData"] as? [String: Any],
              let translated = responseData["translatedText"] as? String else {
            return nil
        }

        let decoded = HTMLTools.decodeEntities(translated).trimmingCharacters(in: .whitespacesAndNewlines)
        if decoded.isEmpty || decoded.uppercased().contains("MYMEMORY WARNING") {
            return nil
        }
        return decoded
    }

    private func splitIntoChunks(_ text: String, maxLength: Int) -> [String] {
        guard text.count > maxLength else { return [text] }
        var result: [String] = []
        var current = ""
        for word in text.split(separator: " ", omittingEmptySubsequences: true) {
            if current.isEmpty {
                current = String(word)
            } else if current.count + 1 + word.count <= maxLength {
                current += " " + word
            } else {
                result.append(current)
                current = String(word)
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    private func persistCache() {
        if let data = try? JSONEncoder().encode(cache) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }
}
