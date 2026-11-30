import SwiftUI

struct PortalsOverviewView: View {
    @ObservedObject var store: TheaterStore

    private var lang: AppLanguage { store.language }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L10n.navTitle(.portals, lang))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(SandFlatTheme.textPrimary)
                    Spacer()
                    Button {
                        Task { await store.reloadAll() }
                    } label: {
                        Label(L10n.t("refresh", lang), systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(FlatMatButtonStyle(variant: .accent))
                }

                FlatMatCard(title: "\(L10n.t("portals.header", lang)) (\(lang.codeUpper))") {
                    VStack(spacing: 8) {
                        ForEach(store.portalHealth) { p in
                            HStack {
                                Circle()
                                    .fill(p.isHealthy ? SandFlatTheme.success : SandFlatTheme.danger)
                                    .frame(width: 8, height: 8)
                                Text(p.name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(SandFlatTheme.textPrimary)
                                Spacer()
                                FlatTag(text: p.statusText, tone: p.isHealthy ? .ok : .danger)
                            }
                            if p.id != store.portalHealth.last?.id {
                                Divider().overlay(SandFlatTheme.borderSubtle)
                            }
                        }
                    }
                }

                FlatMatCard(title: L10n.t("rule.title", lang)) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.t("rule.desc", lang))
                            .font(.system(size: 12.5))
                            .foregroundStyle(SandFlatTheme.textPrimary)
                        HStack(spacing: 6) {
                            FlatTag(text: L10n.t("rule.posters", lang), tone: .ok)
                            FlatTag(text: L10n.t("rule.videos", lang), tone: .ok)
                            FlatTag(text: L10n.t("rule.fallback", lang), tone: .warn)
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(SandFlatTheme.windowBackground)
    }
}

struct SettingsView: View {
    @ObservedObject var store: TheaterStore
    @State private var draftKey: String = ""
    @State private var savedBadge: Bool = false

    private var lang: AppLanguage { store.language }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(L10n.navTitle(.settings, lang))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(SandFlatTheme.textPrimary)

                FlatMatCard(title: L10n.t("settings.lang", lang)) {
                    HStack(spacing: 6) {
                        ForEach(AppLanguage.allCases) { option in
                            Button {
                                store.language = option
                            } label: {
                                Text("\(option.codeUpper) · \(option.displayName)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .foregroundStyle(store.language == option ? Color.white : SandFlatTheme.textPrimary)
                                    .background(
                                        store.language == option ? SandFlatTheme.accent : SandFlatTheme.subSurface,
                                        in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                FlatMatCard(title: L10n.t("settings.theme", lang)) {
                    HStack(spacing: 6) {
                        ForEach(AppThemeMode.allCases) { mode in
                            Button {
                                store.themeMode = mode
                            } label: {
                                Label(
                                    L10n.t(mode == .light ? "settings.theme.light" : "settings.theme.dark", lang),
                                    systemImage: mode == .light ? "sun.max" : "moon"
                                )
                                .font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .foregroundStyle(store.themeMode == mode ? Color.white : SandFlatTheme.textPrimary)
                                .background(
                                    store.themeMode == mode ? SandFlatTheme.accent : SandFlatTheme.subSurface,
                                    in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                FlatMatCard(title: L10n.t("settings.translation", lang)) {
                    HStack(spacing: 10) {
                        Image(systemName: "character.book.closed")
                            .font(.system(size: 18))
                            .foregroundStyle(SandFlatTheme.accent)
                        Text(L10n.t("settings.translation.desc", lang))
                            .font(.system(size: 12.5))
                            .foregroundStyle(SandFlatTheme.textSecondary)
                    }
                }

                FlatMatCard(title: L10n.t("upd.title", lang)) {
                    UpdateSection(lang: lang)
                }

                FlatMatCard(title: L10n.t("settings.tmdb.title", lang)) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.t("settings.tmdb.hint", lang))
                            .font(.system(size: 12))
                            .foregroundStyle(SandFlatTheme.textSecondary)

                        HStack(spacing: 8) {
                            SecureField("v3 API Key / Bearer Token", text: $draftKey)
                                .textFieldStyle(.plain)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(SandFlatTheme.inputSurface, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                        .strokeBorder(SandFlatTheme.border, lineWidth: 1)
                                )

                            Button(L10n.t("settings.tmdb.save", lang)) {
                                store.tmdbApiKey = draftKey
                                savedBadge = true
                                Task { await store.reloadAll() }
                            }
                            .buttonStyle(FlatMatButtonStyle(variant: .accent))

                            if !store.tmdbApiKey.isEmpty {
                                Button(L10n.t("settings.tmdb.clear", lang)) {
                                    draftKey = ""
                                    store.tmdbApiKey = ""
                                    Task { await store.reloadAll() }
                                }
                                .buttonStyle(FlatMatButtonStyle(variant: .secondary))
                            }
                        }

                        if savedBadge {
                            FlatTag(text: "OK", tone: .ok)
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(SandFlatTheme.windowBackground)
        .onAppear { draftKey = store.tmdbApiKey }
    }
}

struct UpdateSection: View {
    let lang: AppLanguage
    @ObservedObject private var updater = Updater.shared
    @AppStorage("autoUpdate") private var auto = true

    private var status: String {
        func t(_ key: String, _ arg: String) -> String { String(format: L10n.t(key, lang), arg) }
        switch updater.state {
        case .idle: return t("upd.version", updater.currentVersion)
        case .checking: return L10n.t("upd.checking", lang)
        case .upToDate: return t("upd.uptodate", updater.currentVersion)
        case .available(let v): return t("upd.available", v)
        case .downloading: return L10n.t("upd.downloading", lang)
        case .failed(let e): return t("upd.failed", L10n.t(e.key, lang))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(L10n.t("upd.auto", lang), isOn: $auto)
                .toggleStyle(.checkbox)
                .font(.system(size: 12.5))
                .tint(SandFlatTheme.accent)
            HStack(spacing: 8) {
                Button(L10n.t("upd.check", lang)) { Task { await updater.check() } }
                    .buttonStyle(FlatMatButtonStyle())
                    .disabled(updater.state == .checking || updater.state == .downloading)
                if case .available(let v) = updater.state {
                    Button(String(format: L10n.t("upd.install", lang), v)) { Task { await updater.install() } }
                        .buttonStyle(FlatMatButtonStyle(variant: .accent))
                }
            }
            Text(status)
                .font(.system(size: 12))
                .foregroundStyle(SandFlatTheme.textSecondary)
            if case .available = updater.state, updater.isBusy() {
                Text(L10n.t("upd.busy", lang))
                    .font(.system(size: 12))
                    .foregroundStyle(SandFlatTheme.textSecondary)
            }
        }
    }
}

struct PeopleDirectoryView: View {
    @ObservedObject var store: TheaterStore
    @State private var hoveredID: String?

    private var lang: AppLanguage { store.language }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.navTitle(.people, lang))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(SandFlatTheme.textPrimary)

                let people = store.allKnownPeople
                if people.isEmpty {
                    FlatMatCard {
                        Text(L10n.t("people.empty", lang))
                            .font(.system(size: 12.5))
                            .foregroundStyle(SandFlatTheme.textSecondary)
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                        ForEach(people) { person in
                            Button {
                                store.openPerson(person)
                            } label: {
                                HStack(spacing: 10) {
                                    CastAvatarView(member: person, size: 40)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(person.name)
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(SandFlatTheme.textPrimary)
                                            .lineLimit(1)
                                        Text(person.role)
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(SandFlatTheme.textSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(10)
                                .background(
                                    hoveredID == person.id ? SandFlatTheme.rowHover : SandFlatTheme.panelSurface,
                                    in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                        .strokeBorder(SandFlatTheme.border, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .onHover { over in hoveredID = over ? person.id : nil }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(SandFlatTheme.windowBackground)
    }
}
