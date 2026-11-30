import AppKit
import Combine
import SwiftUI

@main
struct mTHEATERLauncher {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindow: NSWindow?
    private var keyMonitor: Any?
    private static let sizeKey = "mTHEATER.mainWindowSize"
    private var languageObserver: AnyCancellable?
    let store = TheaterStore()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        languageObserver = store.$language.sink { [weak self] lang in self?.setupMainMenu(lang) }
        store.applyAppearance()
        showMainWindow()
        installEscapeMonitor()
        Updater.shared.isBusy = { [weak store] in (store?.isVideoOverlayOpen ?? false) || (store?.isLoading ?? false) }
        Updater.shared.start()
        // Options d'essai : `--settings` et `--about` ouvrent directement ces écrans.
        if CommandLine.arguments.contains("--settings") { store.sidebarSection = .settings }
        if CommandLine.arguments.contains("--about") { showAbout() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    private func installEscapeMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.keyCode == 53 else { return event } // Esc
            if self.store.activePersonDetails != nil {
                self.store.closePerson()
                return nil
            }
            if self.store.isVideoOverlayOpen {
                self.store.closeVideoPlayer()
                return nil
            }
            if self.store.isGridDetailSheetOpen {
                self.store.closeGridDetail()
                return nil
            }
            return event
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow() }
        return true
    }

    func showMainWindow() {
        if mainWindow == nil {
            let defaultSize = NSSize(width: 1320, height: 780)
            let minSize = NSSize(width: 1120, height: 680)

            let w = NSWindow(
                contentRect: NSRect(origin: .zero, size: defaultSize),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isReleasedWhenClosed = false
            w.title = "mTHEATER"
            w.backgroundColor = SandFlatTheme.bgNS
            w.minSize = minSize
            w.isMovableByWindowBackground = false

            let tb = NSToolbar(identifier: "mtheater.main")
            tb.showsBaselineSeparator = false
            w.toolbar = tb
            w.toolbarStyle = .unified

            let host = NSHostingController(rootView: ContentView(store: store))
            host.sizingOptions = []
            w.contentViewController = host

            let saved = NSSizeFromString(UserDefaults.standard.string(forKey: Self.sizeKey) ?? "")
            var size = (saved.width >= minSize.width && saved.height >= minSize.height) ? saved : defaultSize

            if let zone = (NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main)?.visibleFrame {
                size = NSSize(width: min(size.width, zone.width), height: min(size.height, zone.height))
                w.setFrame(
                    NSRect(
                        x: (zone.midX - size.width / 2).rounded(),
                        y: (zone.midY - size.height / 2).rounded(),
                        width: size.width,
                        height: size.height
                    ),
                    display: false
                )
            } else {
                w.setContentSize(size)
                w.center()
            }

            NotificationCenter.default.addObserver(forName: NSWindow.didEndLiveResizeNotification, object: w, queue: .main) { [weak w] _ in
                Task { @MainActor in
                    guard let win = w, !win.styleMask.contains(.fullScreen) else { return }
                    UserDefaults.standard.set(NSStringFromSize(win.frame.size), forKey: Self.sizeKey)
                }
            }

            mainWindow = w
        }

        if AppEdition.isSilent {
            mainWindow?.orderBack(nil)
        } else {
            mainWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate()
        }
        DispatchQueue.main.async { [weak mainWindow] in
            mainWindow?.makeFirstResponder(nil)
        }
    }

    @objc private func refreshAction() {
        Task { await store.reloadAll() }
    }

    @objc private func showAbout() {
        About.show(store.language)
    }

    @objc private func showSettings() {
        showMainWindow()
        store.sidebarSection = .settings
    }

    @objc private func checkUpdates() {
        showSettings()
        Task { await Updater.shared.check() }
    }

    private func setupMainMenu(_ lang: AppLanguage) {
        func t(_ key: String) -> String { L10n.t(key, lang) }
        @discardableResult
        func add(_ menu: NSMenu, _ key: String, _ action: Selector, _ shortcut: String = "", own: Bool = false) -> NSMenuItem {
            let item = menu.addItem(withTitle: t(key), action: action, keyEquivalent: shortcut)
            if own { item.target = self }
            return item
        }
        let mainMenu = NSMenu()
        func submenu(_ title: String) -> NSMenu {
            let item = NSMenuItem()
            let menu = NSMenu(title: title)
            item.submenu = menu
            mainMenu.addItem(item)
            return menu
        }

        let appMenu = submenu("mTHEATER")
        add(appMenu, "menu.settings", #selector(showSettings), ",", own: true)
        add(appMenu, "menu.checkUpdates", #selector(checkUpdates), own: true)
        appMenu.addItem(.separator())
        add(appMenu, "about.menu", #selector(showAbout), own: true)
        add(appMenu, "menu.quit", #selector(NSApplication.terminate(_:)), "q")

        // Menu Édition : sans lui, ⌘C et ⌘V n'agissent pas dans les champs de saisie (clé TMDb, recherche).
        let editMenu = submenu(t("menu.edit"))
        add(editMenu, "menu.undo", Selector(("undo:")), "z")
        add(editMenu, "menu.redo", Selector(("redo:")), "Z")
        editMenu.addItem(.separator())
        add(editMenu, "menu.cut", #selector(NSText.cut(_:)), "x")
        add(editMenu, "menu.copy", #selector(NSText.copy(_:)), "c")
        add(editMenu, "menu.paste", #selector(NSText.paste(_:)), "v")
        add(editMenu, "menu.selectAll", #selector(NSText.selectAll(_:)), "a")

        let viewMenu = submenu(t("menu.view"))
        add(viewMenu, "menu.refresh", #selector(refreshAction), "r", own: true)
        add(viewMenu, "menu.close", #selector(NSWindow.performClose(_:)), "w")

        NSApp.mainMenu = mainMenu
    }
}
