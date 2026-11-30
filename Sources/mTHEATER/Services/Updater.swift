// Mise à jour depuis les releases GitHub : recherche, téléchargement, vérification de la signature, remplacement.
import AppKit
import Foundation

enum VersionCompare {
    static func parts(_ v: String) -> [Int] {
        v.trimmingCharacters(in: CharacterSet(charactersIn: "vV ")).split(separator: ".").map { Int($0.filter(\.isNumber)) ?? 0 }
    }
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
}

@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(version: String)
        case downloading
        case failed(UpdateError)
    }

    enum UpdateError: Error, Equatable {
        case noRelease, download, badSignature, badVersion

        var key: String {
            switch self {
            case .noRelease: return "upd.err.none"
            case .download: return "upd.err.download"
            case .badSignature: return "upd.err.signature"
            case .badVersion: return "upd.err.version"
            }
        }
    }

    static let repo = "starbudweiser/mTHEATER"
    static let teamID = "35KLMK53PN"                   // seule signature acceptée pour une mise à jour
    private let interval: TimeInterval = 24 * 3600

    @Published private(set) var state: State = .idle
    /// Vrai tant qu'une bande-annonce est ouverte ou qu'un chargement tourne : aucune installation.
    var isBusy: () -> Bool = { false }
    private var assetURL: URL?
    private var timer: Timer?

    var currentVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }
    var autoUpdate: Bool { UserDefaults.standard.object(forKey: "autoUpdate") as? Bool ?? true }

    /// Une recherche par jour ; l'installation automatique attend que l'appli soit libre.
    func start() {
        guard !AppEdition.isDev, timer == nil else { return }   // l'édition de développement ne se met jamais à jour seule
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            Task { @MainActor in Updater.shared.tick() }
        }
        tick()
    }

    private func tick() {
        guard autoUpdate else { return }
        switch state {
        case .available:
            if !isBusy() { Task { await install() } }
        case .idle, .upToDate, .failed:
            let last = UserDefaults.standard.object(forKey: "updateLastCheck") as? Date ?? .distantPast
            if Date().timeIntervalSince(last) > interval { Task { await check() } }
        case .checking, .downloading:
            break
        }
    }

    func check() async {
        guard state != .checking, state != .downloading else { return }
        state = .checking
        // Date notée avant l'appel : un échec ne relance pas une recherche chaque minute.
        UserDefaults.standard.set(Date(), forKey: "updateLastCheck")
        do {
            var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.timeoutInterval = 20
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else { throw UpdateError.noRelease }
            guard VersionCompare.isNewer(tag, than: currentVersion) else { state = .upToDate; return }
            let assets = json["assets"] as? [[String: Any]] ?? []
            let zip = assets.first { ($0["name"] as? String)?.hasSuffix(".zip") == true }
            guard let s = zip?["browser_download_url"] as? String, let url = URL(string: s) else { throw UpdateError.noRelease }
            assetURL = url
            state = .available(version: tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV")))
        } catch {
            state = .failed(error as? UpdateError ?? .download)
        }
    }

    /// Télécharge la nouvelle version, vérifie sa signature, puis remplace l'appli et la relance.
    func install() async {
        guard case .available(let version) = state, let url = assetURL, !isBusy() else { return }
        state = .downloading
        do {
            let work = FileManager.default.temporaryDirectory.appendingPathComponent("mTHEATER-update-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            let (tmp, resp) = try await URLSession.shared.download(from: url)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.download }
            let zip = work.appendingPathComponent("update.zip")
            try FileManager.default.moveItem(at: tmp, to: zip)
            let out = work.appendingPathComponent("out")
            try await Self.run("/usr/bin/ditto", ["-x", "-k", zip.path, out.path])
            let app = out.appendingPathComponent("mTHEATER.app")
            try await verify(app)
            guard !isBusy() else { state = .available(version: version); return }   // une lecture a démarré entre-temps
            try Self.swapAndRelaunch(new: app, work: work)
        } catch {
            state = .failed(error as? UpdateError ?? .download)
        }
    }

    /// La nouvelle appli doit être valide, signée par la même équipe et plus récente.
    private func verify(_ app: URL) async throws {
        try await Self.run("/usr/bin/codesign", ["--verify", "--deep", "--strict", app.path])
        let info = try await Self.run("/usr/bin/codesign", ["-dv", "--verbose=2", app.path])
        guard info.contains("TeamIdentifier=\(Self.teamID)") else { throw UpdateError.badSignature }
        guard let plist = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
              plist["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              let v = plist["CFBundleShortVersionString"] as? String,
              VersionCompare.isNewer(v, than: currentVersion) else { throw UpdateError.badVersion }
    }

    /// Un petit script détaché attend la fin de l'appli, remplace le paquet puis relance la nouvelle version.
    /// Les chemins passent en arguments : aucun n'est interprété par le shell.
    private static func swapAndRelaunch(new: URL, work: URL) throws {
        let script = work.appendingPathComponent("swap.sh")
        let body = """
        #!/bin/sh
        while kill -0 "$1" 2>/dev/null; do sleep 0.3; done
        rm -rf "$3.old"
        mv "$3" "$3.old" || exit 1
        if /usr/bin/ditto "$2" "$3"; then rm -rf "$3.old"; else rm -rf "$3"; mv "$3.old" "$3"; fi
        /usr/bin/open -g "$3"
        rm -rf "$4"
        """
        try body.write(to: script, atomically: true, encoding: .utf8)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = [script.path, String(ProcessInfo.processInfo.processIdentifier), new.path, Bundle.main.bundlePath, work.path]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        NSApp.terminate(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { exit(0) }     // terminate() peut rester sans effet derrière une fenêtre modale
    }

    @discardableResult
    private static func run(_ exe: String, _ args: [String]) async throws -> String {
        try await Task.detached {
            let p = Process(), pipe = Pipe()
            p.executableURL = URL(fileURLWithPath: exe)
            p.arguments = args
            p.standardOutput = pipe
            p.standardError = pipe
            try p.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            guard p.terminationStatus == 0 else {
                throw exe.hasSuffix("codesign") ? UpdateError.badSignature : UpdateError.download
            }
            return String(decoding: data, as: UTF8.self)
        }.value
    }
}
