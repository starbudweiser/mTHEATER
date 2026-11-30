// Fenêtre « À propos », d'après le modèle de Socle (swift/AboutWindow.swift) aux couleurs de mTHEATER.
import AppKit
import SwiftUI

private final class FillView: NSView {
    let fill: NSColor
    init(_ fill: NSColor) { self.fill = fill; super.init(frame: .zero); wantsLayer = true }
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { effectiveAppearance.performAsCurrentDrawingAppearance { layer?.backgroundColor = fill.cgColor } }
    override func viewDidChangeEffectiveAppearance() { needsDisplay = true }
}

@MainActor
enum About {
    private static var window: NSWindow?
    private static var language: AppLanguage?
    private static let sideMargin: CGFloat = 28
    private static let textWidth: CGFloat = 300
    private static let supportURL = URL(string: "https://github.com/sponsors/starbudweiser")!

    @MainActor private final class SupportOpener: NSObject { @objc func go() { NSWorkspace.shared.open(About.supportURL) } }
    private static let supportOpener = SupportOpener()

    static func show(_ lang: AppLanguage) {
        if window == nil || language != lang {
            window?.close()
            window = makeWindow(lang)
            language = lang
        }
        guard let w = window else { return }
        if let host = NSApp.windows.first(where: { $0 !== w && $0.isVisible && $0.canBecomeMain }) {
            let f = host.frame
            w.setFrameOrigin(NSPoint(x: f.midX - w.frame.width / 2, y: f.midY - w.frame.height / 2))
        } else {
            w.center()
        }
        if AppEdition.isSilent {
            w.orderBack(nil)
        } else {
            NSApp.activate()
            w.makeKeyAndOrderFront(nil)
        }
    }

    private static func label(_ text: String, size: CGFloat = 12, bold: Bool = false, secondary: Bool = false) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let string = NSMutableAttributedString(string: text, attributes: [
            .font: bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size),
            .paragraphStyle: paragraph,
            .foregroundColor: secondary ? SandFlatTheme.textSecondaryNS : SandFlatTheme.textPrimaryNS
        ])
        // Lettre minuscule du nom en couleur (règle Socle « Nom de l'appli »)
        var search = NSRange(location: 0, length: string.length)
        while true {
            let found = (text as NSString).range(of: "mTHEATER", options: [], range: search)
            if found.location == NSNotFound { break }
            string.addAttribute(.foregroundColor, value: SandFlatTheme.accentNS, range: NSRange(location: found.location, length: 1))
            let next = found.location + found.length
            search = NSRange(location: next, length: string.length - next)
        }
        field.attributedStringValue = string
        field.alignment = .center
        field.preferredMaxLayoutWidth = textWidth
        field.isSelectable = false
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(lessThanOrEqualToConstant: textWidth).isActive = true
        return field
    }

    private static func makeWindow(_ lang: AppLanguage) -> NSWindow {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        func t(_ key: String) -> String { L10n.t(key, lang) }

        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 84).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 84).isActive = true

        let support = NSButton(title: "", target: supportOpener, action: #selector(SupportOpener.go))
        support.isBordered = false
        support.attributedTitle = NSAttributedString(string: "♥ " + t("about.support"), attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: SandFlatTheme.textPrimaryNS,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ])

        let views: [NSView] = [
            icon,
            label("mTHEATER", size: 17, bold: true),
            label(String(format: t("about.version"), version, build), secondary: true),
            label(t("about.tagline")),
            label("Starbudweiser & Claude Code (Anthropic)", bold: true),
            label(t("about.license")),
            label(t("about.collection"), secondary: true),
            label(t("about.disclaimer"), secondary: true),
            label(t("about.credit"), secondary: true),
            support
        ]
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(6, after: views[1])
        stack.setCustomSpacing(18, after: views[2])
        stack.edgeInsets = NSEdgeInsets(top: 28, left: sideMargin, bottom: 28, right: sideMargin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: textWidth + 2 * sideMargin).isActive = true

        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = t("about.menu")
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.backgroundColor = SandFlatTheme.bgNS

        let content = FillView(SandFlatTheme.bgNS)
        let bar = FillView(SandFlatTheme.panelNS)
        bar.translatesAutoresizingMaskIntoConstraints = false
        let rule = FillView(SandFlatTheme.borderNS)
        rule.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)
        content.addSubview(bar)
        bar.addSubview(rule)
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: content.topAnchor), bar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: content.trailingAnchor), bar.heightAnchor.constraint(equalToConstant: 30),
            rule.leadingAnchor.constraint(equalTo: bar.leadingAnchor), rule.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            rule.bottomAnchor.constraint(equalTo: bar.bottomAnchor), rule.heightAnchor.constraint(equalToConstant: 1),
            stack.topAnchor.constraint(equalTo: bar.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
        window.contentView = content
        content.layoutSubtreeIfNeeded()
        content.layoutSubtreeIfNeeded() // les textes à la ligne ne connaissent leur hauteur qu'après une première passe
        window.setContentSize(content.fittingSize)
        return window
    }
}
