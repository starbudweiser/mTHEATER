import AVFoundation
import AVKit
import SwiftUI
import WebKit

/// Lecteur vidéo interne glissant recouvrant 100 % de la fenêtre de l'application.
struct SlidingVideoOverlay: View {
    @ObservedObject var store: TheaterStore
    let item: TheaterItem

    @State private var player: AVPlayer?
    @State private var resolvedStreamURL: URL?
    @State private var isResolvingStream: Bool = false
    @State private var hoveredTrailerID: String?

    private var lang: AppLanguage { store.language }
    private var bundle: LocalizedMediaBundle? { item.bundle(for: lang) }
    private var trailers: [TrailerItem] { bundle?.nativeTrailers ?? [] }
    private var activeTrailer: TrailerItem? {
        guard !trailers.isEmpty else { return nil }
        let idx = min(max(0, store.activeTrailerIndex), trailers.count - 1)
        return trailers[idx]
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider().overlay(SandFlatTheme.border)
            contentSplit
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SandFlatTheme.windowBackground)
        .task(id: "\(item.id)|\(store.activeTrailerIndex)") {
            stopPlayback()
            resolvedStreamURL = nil
            if activeTrailer?.streamURL == nil {
                await store.enrichIfNeeded(item: item)
            }
            if activeTrailer?.streamURL == nil,
               let webURL = activeTrailer?.webPageURL,
               !(webURL.host?.contains("youtube.com") == true && webURL.path.contains("/embed/")) {
                isResolvingStream = true
                resolvedStreamURL = await PortalAggregator.shared.resolveDirectVideoURL(from: webURL)
                isResolvingStream = false
            }
            configurePlayer()
        }
        .onChange(of: activeTrailer?.streamURL) { _, _ in configurePlayer() }
        .onChange(of: store.isVideoOverlayOpen) { _, isOpen in
            if !isOpen {
                stopPlayback()
            }
        }
        .onDisappear {
            stopPlayback()
        }
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            Button {
                stopPlayback()
                store.closeVideoPlayer()
            } label: {
                Label(L10n.t("back.sheet", lang), systemImage: "chevron.left")
            }
            .buttonStyle(FlatMatButtonStyle(variant: .secondary, compact: true))
            .keyboardShortcut(.escape, modifiers: [])

            Text("\(bundle?.title ?? item.englishFallbackTitle) — \(activeTrailer?.title ?? "")")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(SandFlatTheme.textPrimary)
                .lineLimit(1)

            Spacer()

            if let tr = activeTrailer {
                FlatTag(text: "\(tr.sourceName) · \(lang.codeUpper)", tone: .accent)
                if let webURL = tr.webPageURL {
                    Link(destination: webURL) {
                        Label(L10n.t("viewer.open.browser", lang), systemImage: "arrow.up.right.square")
                    }
                    .buttonStyle(FlatMatButtonStyle(variant: .secondary, compact: true))
                }
            }

            Button {
                stopPlayback()
                store.closeVideoPlayer()
            } label: {
                Label(L10n.t("close", lang), systemImage: "xmark")
            }
            .buttonStyle(FlatMatButtonStyle(variant: .secondary, compact: true))
        }
        .padding(.horizontal, 18)
        .frame(height: 50)
        .background(SandFlatTheme.windowBackground)
    }

    private var contentSplit: some View {
        HStack(spacing: 16) {
            // Zone vidéo 16:9 principale
            ZStack {
                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                    .fill(Color(hex: "#0E0E12"))

                if store.isVideoOverlayOpen, let tr = activeTrailer {
                    if let _ = (tr.streamURL ?? resolvedStreamURL), let player {
                        NativeAVPlayerView(player: player)
                    } else if isResolvingStream || (tr.streamURL == nil && store.isEnrichingDetail) {
                        ProgressView()
                            .controlSize(.large)
                            .tint(.white)
                    } else if let webURL = tr.webPageURL {
                        TrailerWebView(url: webURL)
                    } else {
                        Text(L10n.t("no.native.trailer", lang))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                    .strokeBorder(SandFlatTheme.border, lineWidth: 1)
            )

            // Colonne playlist + synopsis
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.t("trailers", lang).uppercased())
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(SandFlatTheme.textMuted)

                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(Array(trailers.enumerated()), id: \.element.id) { idx, tr in
                            let isSelected = idx == store.activeTrailerIndex
                            Button {
                                store.activeTrailerIndex = idx
                            } label: {
                                HStack(spacing: 10) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                            .fill(isSelected ? Color.white.opacity(0.22) : SandFlatTheme.accent)
                                            .frame(width: 32, height: 32)
                                        Image(systemName: isSelected ? "pause.fill" : "play.fill")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tr.title)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(isSelected ? Color.white : SandFlatTheme.textPrimary)
                                            .lineLimit(1)
                                        Text("\(tr.sourceName) · \(tr.duration) · \(lang.codeUpper)")
                                            .font(.system(size: 11))
                                            .foregroundStyle(isSelected ? Color.white.opacity(0.85) : SandFlatTheme.textSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(10)
                                .background(
                                    playlistBg(selected: isSelected, hovered: hoveredTrailerID == tr.id),
                                    in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                                        .strokeBorder(isSelected ? Color.clear : SandFlatTheme.border, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .onHover { over in hoveredTrailerID = over ? tr.id : nil }
                        }
                    }
                }

                Spacer(minLength: 0)

                FlatMatCard(title: L10n.t("synopsis", lang)) {
                    ScrollView {
                        Text(bundle?.synopsis ?? L10n.t("no.synopsis", lang))
                            .font(.system(size: 12))
                            .foregroundStyle(SandFlatTheme.textSecondary)
                            .lineSpacing(2)
                    }
                    .frame(maxHeight: 150)
                }
            }
            .padding(12)
            .frame(width: 310)
            .background(SandFlatTheme.rowAlternate, in: RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SandFlatTheme.cornerRadius, style: .continuous)
                    .strokeBorder(SandFlatTheme.border, lineWidth: 1)
            )
        }
        .padding(18)
    }

    private func playlistBg(selected: Bool, hovered: Bool) -> Color {
        if selected { return SandFlatTheme.accent }
        if hovered { return SandFlatTheme.rowHover }
        return SandFlatTheme.panelSurface
    }

    private func stopPlayback() {
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
    }

    private func configurePlayer() {
        stopPlayback()
        guard store.isVideoOverlayOpen,
              let tr = activeTrailer,
              let url = tr.streamURL ?? resolvedStreamURL else { return }
        let ext = url.pathExtension.lowercased()
        guard ["mp4", "m4v", "mov", "m3u8"].contains(ext) || url.absoluteString.contains(".mp4") || url.absoluteString.contains(".m3u8") else {
            return
        }
        let asset = AVURLAsset(url: url, options: [
            "AVURLAssetHTTPHeaderFieldsKey": [
                "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
            ]
        ])
        let avItem = AVPlayerItem(asset: asset)
        let av = AVPlayer(playerItem: avItem)
        av.play()
        player = av
    }
}

struct NativeAVPlayerView: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.controlsStyle = .inline
        view.videoGravity = .resizeAspect
        view.showsFullScreenToggleButton = true
        view.autoresizingMask = [.width, .height]
        view.player = player
        return view
    }

    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        if nsView.player !== player {
            nsView.player = player
        }
    }

    static func dismantleNSView(_ nsView: AVPlayerView, coordinator: ()) {
        nsView.player?.pause()
        nsView.player = nil
    }
}

struct TrailerWebView: NSViewRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: cfg)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if webView.url != url {
            webView.load(URLRequest(url: url))
        }
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.navigationDelegate = nil
        webView.stopLoading()
        webView.pauseAllMediaPlayback(completionHandler: nil)
        webView.closeAllMediaPresentations(completionHandler: nil)
        webView.evaluateJavaScript(
            "document.querySelectorAll('video,audio').forEach(function(m){m.pause();m.muted=true;m.src='';m.load();});",
            completionHandler: nil
        )
        webView.loadHTMLString("", baseURL: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.evaluateJavaScript(
                "var v=document.querySelector('video');if(v){v.play().catch(function(){});}",
                completionHandler: nil
            )
        }
    }
}
