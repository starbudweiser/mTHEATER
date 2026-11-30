import Foundation

/// Édition en cours : la version de développement (bundle id `….dev`) a ses propres données et ne se met jamais à jour seule.
enum AppEdition {
    static let bundleID = Bundle.main.bundleIdentifier ?? "fr.stephan.mtheater"
    static let isDev = bundleID.hasSuffix(".dev")
    static let dataFolderName = isDev ? "mTHEATER Dev" : "mTHEATER"
    /// `--silent` : lancement discret pour les essais, sans prendre le focus.
    static let isSilent = CommandLine.arguments.contains("--silent")
}
