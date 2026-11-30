import XCTest
@testable import mTHEATER

final class TheaterTests: XCTestCase {
    func testHTMLEntityAndWebediaDecoding() {
        let decoded = HTMLTools.decodeEntities("Ast&eacute;rix &amp; L&#39;Alba")
        XCTAssertEqual(decoded, "Astérix & L'Alba")

        let trailerPath = HTMLTools.decodeEntities("/video/player_gen_cmedia=20639418&amp;cfilm=313265.html")
        XCTAssertEqual(trailerPath, "/video/player_gen_cmedia=20639418&cfilm=313265.html")

        // "/film/fichefilm_gen_cfilm=313265.html" encoded with Webedia ACr prefix
        let b64 = Data("/film/fichefilm_gen_cfilm=313265.html".utf8).base64EncodedString()
        let token = "ACr" + String(b64.prefix(3)) + "ACr" + String(b64.dropFirst(3))
        XCTAssertEqual(HTMLTools.decodeWebediaSpanPath(token), "/film/fichefilm_gen_cfilm=313265.html")
    }

    func testStrictLanguageMediaIsolation() {
        let enBundle = LocalizedMediaBundle(
            language: .en,
            title: "Original Title",
            synopsis: "English overview.",
            isSynopsisTranslatedFromEnglish: false,
            genres: ["Sci-Fi"],
            releaseDateText: "Dec 4, 2026",
            releaseDate: Date(),
            sourcePortal: "Rotten Tomatoes",
            portalDetailURL: nil,
            nativePosterURL: URL(string: "https://example.com/en-poster.jpg"),
            nativeTrailers: [
                TrailerItem(id: "en1", title: "EN Trailer", language: .en, sourceName: "RT", duration: "2:00", streamURL: nil, webPageURL: nil, thumbnailURL: nil)
            ],
            nativePhotoURLs: []
        )

        let frBundle = LocalizedMediaBundle(
            language: .fr,
            title: "Original Title",
            synopsis: "Synopsis traduit",
            isSynopsisTranslatedFromEnglish: true,
            genres: ["Sci-Fi"],
            releaseDateText: "4 déc. 2026",
            releaseDate: Date(),
            sourcePortal: "TMDb",
            portalDetailURL: nil,
            nativePosterURL: nil,
            nativeTrailers: [],
            nativePhotoURLs: []
        )

        let item = TheaterItem(
            id: "test1",
            kind: .movie,
            tmdbID: nil,
            imdbID: nil,
            runtimeText: "2h",
            releaseDate: Date(),
            accentPairHex: ["#7D4349", "#231416"],
            localized: ["en": enBundle, "fr": frBundle],
            englishFallbackTitle: "Original Title",
            englishFallbackSynopsis: "English overview.",
            cast: [],
            releases: []
        )

        XCTAssertNotNil(item.bundle(for: .en)?.nativePosterURL)
        XCTAssertNil(item.bundle(for: .fr)?.nativePosterURL)
        XCTAssertEqual(item.bundle(for: .fr)?.nativeTrailers.count, 0)
        XCTAssertEqual(item.bundle(for: .fr)?.isSynopsisTranslatedFromEnglish, true)
    }

    func testReleaseBuckets() {
        let now = Date()
        let cal = Calendar.current
        XCTAssertEqual(ReleaseBucket.from(date: cal.date(byAdding: .day, value: 3, to: now), reference: now), .thisWeek)
        XCTAssertEqual(ReleaseBucket.from(date: cal.date(byAdding: .day, value: 10, to: now), reference: now), .nextWeek)
        XCTAssertEqual(ReleaseBucket.from(date: cal.date(byAdding: .day, value: 25, to: now), reference: now), .nextMonth)
        XCTAssertEqual(ReleaseBucket.from(date: cal.date(byAdding: .day, value: 80, to: now), reference: now), .later)
        XCTAssertEqual(ReleaseBucket.from(date: cal.date(byAdding: .year, value: -40, to: now), reference: now), .later)
    }

    func testDirectVideoExtractionFromTrailerHTML() {
        let escapedHTML = #"""
        {"low":"https:\/\/cdn.example.com\/trailer_sd.mp4","high":"https:\/\/cdn.example.com\/trailer_hd_013.mp4"}
        """#
        XCTAssertEqual(
            PortalAggregator.extractDirectVideoURL(from: escapedHTML)?.absoluteString,
            "https://cdn.example.com/trailer_hd_013.mp4"
        )

        let hlsHTML = #"<script>var src="https://stream.example.com/master.m3u8?token=abc";</script>"#
        XCTAssertEqual(
            PortalAggregator.extractDirectVideoURL(from: hlsHTML)?.absoluteString,
            "https://stream.example.com/master.m3u8?token=abc"
        )
    }

    func testVersionComparison() {
        XCTAssertTrue(VersionCompare.isNewer("v1.0.1", than: "1.0.0"))
        XCTAssertTrue(VersionCompare.isNewer("1.10", than: "1.9.9"))
        XCTAssertFalse(VersionCompare.isNewer("v1.0.0", than: "1.0.0"))
        XCTAssertFalse(VersionCompare.isNewer("1.0", than: "1.0.1"))
    }

    func testNewKeysExistInEveryLanguage() {
        let keys = ["about.menu", "about.version", "about.tagline", "about.license", "about.collection", "about.disclaimer",
                    "about.credit", "about.support", "menu.settings", "menu.quit", "menu.edit", "upd.title", "upd.auto",
                    "upd.check", "upd.install", "upd.version", "upd.failed", "upd.busy", "upd.err.none", "upd.err.version"]
        for lang in AppLanguage.allCases {
            for key in keys {
                XCTAssertNotEqual(L10n.t(key, lang), key, "\(lang.rawValue) \(key)")
                if lang != .en { XCTAssertFalse(L10n.t(key, lang).isEmpty) }
            }
        }
    }
}
