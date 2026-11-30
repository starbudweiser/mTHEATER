import Foundation

enum HTMLTools {
    private static let browserUA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    static func fetchHTML(url: URL, acceptLanguage: String = "fr-FR,fr;q=0.9,en;q=0.8", session: URLSession = .shared) async throws -> String {
        var req = URLRequest(url: url, timeoutInterval: 14)
        req.setValue(browserUA, forHTTPHeaderField: "User-Agent")
        req.setValue(acceptLanguage, forHTTPHeaderField: "Accept-Language")
        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200..<400).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
    }

    static func fetchData(url: URL, session: URLSession = .shared) async throws -> Data {
        var req = URLRequest(url: url, timeoutInterval: 14)
        req.setValue(browserUA, forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200..<400).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }

    static func allMatches(pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return []
        }
        let ns = text as NSString
        let range = NSRange(location: 0, length: ns.length)
        return regex.matches(in: text, options: [], range: range).map { match in
            (0..<match.numberOfRanges).map { idx in
                let r = match.range(at: idx)
                return r.location == NSNotFound ? "" : ns.substring(with: r)
            }
        }
    }

    static func firstMatch(pattern: String, in text: String, group: Int = 1) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators, .caseInsensitive]) else {
            return nil
        }
        let ns = text as NSString
        let range = NSRange(location: 0, length: ns.length)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              group < match.numberOfRanges else {
            return nil
        }
        let r = match.range(at: group)
        return r.location == NSNotFound ? nil : ns.substring(with: r)
    }

    static func extractJSONLDObjects(from html: String) -> [[String: Any]] {
        let blocks = allMatches(pattern: #"<script[^>]+type=["']application/ld\+json["'][^>]*>(.*?)</script>"#, in: html)
        var objects: [[String: Any]] = []
        for block in blocks {
            guard block.count > 1 else { continue }
            let raw = block[1].trimmingCharacters(in: .whitespacesAndNewlines)
            guard let data = raw.data(using: .utf8),
                  let parsed = try? JSONSerialization.jsonObject(with: data) else { continue }
            if let dict = parsed as? [String: Any] {
                if let graph = dict["@graph"] as? [[String: Any]] {
                    objects.append(contentsOf: graph)
                } else {
                    objects.append(dict)
                }
            } else if let arr = parsed as? [[String: Any]] {
                objects.append(contentsOf: arr)
            }
        }
        return objects
    }

    static func stripTags(_ html: String) -> String {
        let noTags = html.replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
        return decodeEntities(noTags)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func decodeEntities(_ text: String) -> String {
        var s = text
        let named: [(String, String)] = [
            ("&amp;", "&"), ("&quot;", "\""), ("&#34;", "\""),
            ("&#39;", "'"), ("&#x27;", "'"), ("&apos;", "'"),
            ("&rsquo;", "’"), ("&lsquo;", "‘"), ("&ldquo;", "“"), ("&rdquo;", "”"),
            ("&nbsp;", " "), ("&hellip;", "…"), ("&mdash;", "—"), ("&ndash;", "–"),
            ("&lt;", "<"), ("&gt;", ">"),
            ("&eacute;", "é"), ("&egrave;", "è"), ("&ecirc;", "ê"), ("&euml;", "ë"),
            ("&agrave;", "à"), ("&acirc;", "â"), ("&ccedil;", "ç"),
            ("&icirc;", "î"), ("&iuml;", "ï"), ("&ocirc;", "ô"),
            ("&ugrave;", "ù"), ("&ucirc;", "û"), ("&uuml;", "ü"),
            ("&ntilde;", "ñ"), ("&aacute;", "á"), ("&iacute;", "í"),
            ("&oacute;", "ó"), ("&uacute;", "ú"), ("&ograve;", "ò"), ("&igrave;", "ì")
        ]
        for (entity, rep) in named {
            s = s.replacingOccurrences(of: entity, with: rep)
        }
        let numeric = allMatches(pattern: #"&#(\d+);"#, in: s)
        for m in numeric where m.count > 1 {
            if let code = UInt32(m[1]), let scalar = UnicodeScalar(code) {
                s = s.replacingOccurrences(of: m[0], with: String(scalar))
            }
        }
        return s
    }

    /// Décode les liens obfusqués Webedia (AlloCiné / SensaCine) de forme `ACr...`.
    static func decodeWebediaSpanPath(_ token: String) -> String? {
        let cleaned = token.replacingOccurrences(of: "ACr", with: "")
        guard let data = Data(base64Encoded: cleaned),
              let path = String(data: data, encoding: .utf8),
              path.hasPrefix("/") else {
            return nil
        }
        return path
    }
}
