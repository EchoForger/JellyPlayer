//
//  MediaViews.swift
//  Shared
//

import SwiftUI
import AVKit

struct MediaRail: View {
    let title: String
    let items: [MediaItem]
    let api: JellyfinAPI

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SubtitleTitleText(text: title)

            PlatformScrollableContainer(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(items) { item in
                        NavigationLink(destination: MediaDetailView(api: api, itemID: item.id)) {
                            PosterCard(item: item, api: api)
                                .frame(width: 176)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
    }
}

private func presentPlayback(api: JellyfinAPI, item: MediaItem, isPresented: Binding<Bool>) {
#if os(macOS)
    PlayerWindowCoordinator.shared.presentPlayer(api: api, item: item)
#else
    isPresented.wrappedValue = true
#endif
}

struct PosterCard: View {
    let item: MediaItem
    let api: JellyfinAPI

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RemoteArtworkView(url: api.imageURL(for: item, kind: .primary))
                .frame(height: 240)
                .cornerRadius(18)

            Text(item.name)
                .font(.headline)
                .lineLimit(2)

            Text(item.metadataLine)
                .font(.footnote)
                .foregroundColor(.secondary)
                .lineLimit(2)
        }
    }
}

struct MediaDetailView: View {
    let api: JellyfinAPI
    let itemID: String
    @ObservedObject private var viewModel: MediaDetailViewModel

    init(api: JellyfinAPI, itemID: String) {
        self.api = api
        self.itemID = itemID
        _viewModel = ObservedObject(wrappedValue: MediaDetailViewModel(api: api, itemID: itemID))
    }

    var body: some View {
        PlatformScrollableContainer {
            VStack(alignment: .leading, spacing: 20) {
                if let detail = viewModel.detail {
                    if detail.type == .series {
                        SeriesDetailSection(
                            api: api,
                            detail: detail,
                            episodes: viewModel.episodes
                        ) { episode in
                            viewModel.selectedPlayableItem = episode
                            presentPlayback(api: api, item: episode, isPresented: $viewModel.isPresentingPlayer)
                        }
                    } else {
                        DefaultDetailSection(detail: detail, api: api) {
                            if let item = viewModel.selectedPlaybackCandidate {
                                presentPlayback(api: api, item: item, isPresented: $viewModel.isPresentingPlayer)
                            }
                        }
                    }
                } else if viewModel.isLoading {
                    LoadingMessageView(message: "正在加载详情…")
                        .frame(maxWidth: .infinity, minHeight: 280)
                } else {
                    EmptyStateView(icon: "film", title: "无法加载详情", message: "这个条目可能已经被服务器移除。")
                }
            }
            .padding(20)
        }
        .platformNavigationTitle("详情")
        .onAppear {
            viewModel.loadIfNeeded()
        }
        .playerPresentation(isPresented: $viewModel.isPresentingPlayer) {
            if let item = viewModel.selectedPlaybackCandidate {
                PlayerView(api: api, item: item)
            }
        }
        .alert(isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Alert(
                title: Text("加载失败"),
                message: Text(viewModel.errorMessage ?? ""),
                dismissButton: .default(Text("知道了"))
            )
        }
    }
}

struct DefaultDetailSection: View {
    let detail: MediaDetail
    let api: JellyfinAPI
    let playAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            RemoteArtworkView(
                url: api.imageURL(for: detail.asMediaItem, kind: .backdrop)
                    ?? api.imageURL(for: detail.asMediaItem, kind: .primary)
            )
            .frame(height: 260)
            .cornerRadius(26)

            VStack(alignment: .leading, spacing: 8) {
                Text(detail.name)
                    .font(.largeTitle)
                    .bold()
                Text(detail.metadataLine)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                if let overview = detail.overview, !overview.isEmpty {
                    Text(overview)
                        .font(.body)
                }
            }

            if detail.playableMediaItem != nil {
                Button(action: playAction) {
                    IconTextRow(text: "播放", systemName: "play.fill", fallbackText: "▶")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(PrimaryButtonStyle())
            }

            if !detail.genres.isEmpty {
                MetaSection(title: "类型", text: detail.genres.joined(separator: " · "))
            }

            if !detail.people.isEmpty {
                MetaSection(title: "演职员", text: detail.people.map { $0.name }.joined(separator: " · "))
            }
        }
    }
}

struct SeriesDetailSection: View {
    let api: JellyfinAPI
    let detail: MediaDetail
    let episodes: [MediaItem]
    let playAction: (MediaItem) -> Void

    private var resumeEpisode: MediaItem? {
        episodes.first {
            guard let progress = $0.playedPercentage else { return false }
            return progress > 0 && progress < 95
        }
    }

    private var primaryEpisode: MediaItem? {
        resumeEpisode ?? episodes.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .top, spacing: 18) {
                RemoteArtworkView(url: api.imageURL(for: detail.asMediaItem, kind: .primary))
                    .frame(width: 120, height: 176)
                    .cornerRadius(20)

                VStack(alignment: .leading, spacing: 10) {
                    Text(detail.name)
                        .font(.largeTitle)
                        .bold()

                    if !detail.metadataLine.isEmpty {
                        Text(detail.metadataLine)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    if let overview = detail.overview, !overview.isEmpty {
                        Text(overview)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .lineLimit(6)
                    }

                    if let episode = primaryEpisode {
                        Button(action: {
                            playAction(episode)
                        }) {
                            IconTextRow(
                                text: resumeEpisode == nil ? "播放第一集" : "继续观看",
                                systemName: "play.fill",
                                fallbackText: "▶"
                            )
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }
            }
            .padding(18)
            .background(Color.secondary.opacity(0.08))
            .cornerRadius(24)

            if !detail.genres.isEmpty {
                MetaSection(title: "类型", text: detail.genres.joined(separator: " · "))
            }

            if !detail.people.isEmpty {
                MetaSection(title: "演职员", text: detail.people.map { $0.name }.joined(separator: " · "))
            }

            if !episodes.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    SubtitleTitleText(text: "剧集")
                    ForEach(episodes) { episode in
                        EpisodeRow(episode: episode) {
                            playAction(episode)
                        }
                    }
                }
            }
        }
    }
}

struct EpisodeRow: View {
    let episode: MediaItem
    let playAction: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Text(episodeCode)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.blue)
                .frame(width: 58, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                Text(episode.name)
                    .font(.headline)
                if !episode.metadataLine.isEmpty {
                    Text(episode.metadataLine)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                if let overview = episode.overview, !overview.isEmpty {
                    Text(overview)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                if let playedPercentage = episode.playedPercentage, playedPercentage > 0 {
                    LinearProgressBar(value: playedPercentage / 100.0)
                }
            }

            Spacer(minLength: 12)

            Button(action: playAction) {
                CompatibilityIcon(systemName: "play.circle.fill", fallbackText: "▶")
                    .font(.system(size: 24, weight: .bold))
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(14)
        .background(Color.secondary.opacity(0.08))
        .cornerRadius(18)
    }

    private var episodeCode: String {
        if let season = episode.parentIndexNumber, let number = episode.indexNumber {
            return "S\(season)E\(number)"
        }
        return "EP"
    }
}

struct PlayerView: View {
    let api: JellyfinAPI
    let item: MediaItem
    @Environment(\.presentationMode) private var presentationMode
    @ObservedObject private var viewModel: PlayerViewModel
    let allowsInlineDismiss: Bool

    init(api: JellyfinAPI, item: MediaItem, allowsInlineDismiss: Bool = true) {
        self.api = api
        self.item = item
        self.allowsInlineDismiss = allowsInlineDismiss
        _viewModel = ObservedObject(wrappedValue: PlayerViewModel(api: api, item: item))
    }

    var body: some View {
        ZStack {
            Color.black.edgesIgnoringSafeArea(.all)

            if let player = viewModel.player {
                PlatformVideoPlayer(player: player)
                    .edgesIgnoringSafeArea(.all)
            } else if viewModel.isLoading {
                VStack(spacing: 16) {
                    ActivityIndicatorView(tint: .white)
                    Text("正在准备播放…")
                        .foregroundColor(.white)
                }
            } else {
                EmptyStateView(icon: "play.slash.fill", title: "无法播放", message: viewModel.errorMessage ?? "当前媒体无法播放")
                    .foregroundColor(.white)
            }
        }
        .overlay(playerTopOverlay, alignment: .top)
        .playerStatusBarHidden()
        .onAppear {
            viewModel.prepareIfNeeded()
        }
        .onDisappear {
            viewModel.stop()
        }
    }

    private var playerTopOverlay: some View {
        VStack(spacing: 0) {
            LinearGradient(
                gradient: Gradient(colors: [Color.black.opacity(0.85), Color.black.opacity(0)]),
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 120)
            .overlay(topBarContent, alignment: .top)
            Spacer()
        }
    }

    private var topBarContent: some View {
        HStack(spacing: 12) {
            if allowsInlineDismiss {
                Button(action: {
                    presentationMode.wrappedValue.dismiss()
                }) {
                    CompatibilityIcon(systemName: "xmark", fallbackText: "×")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.16))
                        .clipShape(Circle())
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.headline)
                    .foregroundColor(.white)
                    .lineLimit(1)
                if let errorMessage = viewModel.errorMessage, !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundColor(Color.white.opacity(0.8))
                        .lineLimit(2)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }
}

struct PlatformVideoPlayer: View {
    let player: AVPlayer

    var body: some View {
#if os(iOS)
        if #available(iOS 14.0, *) {
            VideoPlayer(player: player)
        } else {
            EmptyView()
        }
#elseif os(macOS)
        LegacyMacVideoPlayer(player: player)
#endif
    }
}

#if os(macOS)
private struct LegacyMacVideoPlayer: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.controlsStyle = .floating
        view.player = player
        return view
    }

    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        nsView.player = player
    }
}
#endif

struct SettingsView: View {
    @ObservedObject var appModel: AppModel
    let session: JellyfinSession

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("当前会话")) {
                    SettingsRow(title: "服务器", value: session.serverName)
                    SettingsRow(title: "地址", value: session.baseURL.absoluteString)
                    SettingsRow(title: "用户", value: session.username)
                }

                Section(header: Text("说明")) {
                    Text("当前版本已支持地址探测、登录、首页聚合、全局搜索、详情查看和基础直链播放。")
                    Text("后续可继续补播放状态回传、字幕音轨切换、下载和多服务器能力。")
                }

                Section {
                    Button("退出登录") {
                        appModel.logout()
                    }
                    .foregroundColor(.red)
                }
            }
            .platformNavigationTitle("设置")
        }
        .singleColumnNavigationStyle()
    }
}
