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
            Text(title)
                .font(.title3)
                .bold()

            ScrollView(.horizontal, showsIndicators: false) {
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
    @StateObject private var viewModel: MediaDetailViewModel

    init(api: JellyfinAPI, itemID: String) {
        self.api = api
        self.itemID = itemID
        _viewModel = StateObject(wrappedValue: MediaDetailViewModel(api: api, itemID: itemID))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let detail = viewModel.detail {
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
                        Button(action: {
                            viewModel.isPresentingPlayer = true
                        }) {
                            Label("播放", systemImage: "play.fill")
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

                    if !viewModel.episodes.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("剧集")
                                .font(.title3)
                                .bold()
                            ForEach(viewModel.episodes) { episode in
                                EpisodeRow(api: api, episode: episode) {
                                    viewModel.selectedPlayableItem = episode
                                    viewModel.isPresentingPlayer = true
                                }
                            }
                        }
                    }
                } else if viewModel.isLoading {
                    ProgressView("正在加载详情…")
                        .frame(maxWidth: .infinity, minHeight: 280)
                } else {
                    EmptyStateView(icon: "film.stack", title: "无法加载详情", message: "这个条目可能已经被服务器移除。")
                }
            }
            .padding(20)
        }
        .navigationTitle("详情")
        .onAppear {
            viewModel.loadIfNeeded()
        }
        .sheet(isPresented: $viewModel.isPresentingPlayer) {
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

struct EpisodeRow: View {
    let api: JellyfinAPI
    let episode: MediaItem
    let playAction: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            RemoteArtworkView(url: api.imageURL(for: episode, kind: .primary))
                .frame(width: 120, height: 70)
                .cornerRadius(12)

            VStack(alignment: .leading, spacing: 6) {
                Text(episode.name)
                    .font(.headline)
                Text(episode.metadataLine)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Button(action: playAction) {
                Image(systemName: "play.circle.fill")
                    .font(.title2)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(14)
        .background(Color.secondary.opacity(0.08))
        .cornerRadius(18)
    }
}

struct PlayerView: View {
    let api: JellyfinAPI
    let item: MediaItem
    @Environment(\.presentationMode) private var presentationMode
    @StateObject private var viewModel: PlayerViewModel

    init(api: JellyfinAPI, item: MediaItem) {
        self.api = api
        self.item = item
        _viewModel = StateObject(wrappedValue: PlayerViewModel(api: api, item: item))
    }

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.edgesIgnoringSafeArea(.all)

                if let player = viewModel.player {
                    VideoPlayer(player: player)
                        .edgesIgnoringSafeArea(.all)
                } else if viewModel.isLoading {
                    ProgressView("正在准备播放…")
                } else {
                    EmptyStateView(icon: "play.slash.fill", title: "无法播放", message: viewModel.errorMessage ?? "当前媒体无法播放")
                        .foregroundColor(.white)
                }
            }
            .navigationTitle(item.name)
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button("关闭") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            }
        }
        .onAppear {
            viewModel.prepareIfNeeded()
        }
        .onDisappear {
            viewModel.stop()
        }
    }
}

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
            .navigationTitle("设置")
        }
    }
}
