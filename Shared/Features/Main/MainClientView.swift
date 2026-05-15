//
//  MainClientView.swift
//  Shared
//

import SwiftUI

struct MainClientView: View {
    @ObservedObject var appModel: AppModel
    let session: JellyfinSession

    var body: some View {
        TabView {
            HomeView(api: appModel.api, session: session)
                .tabItem {
                    Text("首页")
                }

            SearchView(api: appModel.api)
                .tabItem {
                    Text("搜索")
                }

            SettingsView(appModel: appModel, session: session)
                .tabItem {
                    Text("设置")
                }
        }
    }
}

struct HomeView: View {
    let api: JellyfinAPI
    let session: JellyfinSession
    @ObservedObject private var viewModel: HomeViewModel

    init(api: JellyfinAPI, session: JellyfinSession) {
        self.api = api
        self.session = session
        _viewModel = ObservedObject(wrappedValue: HomeViewModel(api: api))
    }

    var body: some View {
        NavigationView {
            Group {
                if viewModel.isLoading && viewModel.home == nil {
                    LoadingMessageView(message: "正在加载媒体库…")
                } else if let home = viewModel.home {
                    PlatformScrollableContainer {
                        VStack(alignment: .leading, spacing: 28) {
                            headerCard

                            if !home.resumeItems.isEmpty {
                                MediaRail(title: "继续观看", items: home.resumeItems, api: api)
                            }

                            if !home.latestMovies.isEmpty {
                                MediaRail(title: "最近添加的电影", items: home.latestMovies, api: api)
                            }

                            if !home.latestEpisodes.isEmpty {
                                MediaRail(title: "最近添加的剧集", items: home.latestEpisodes, api: api)
                            }

                            if !home.libraries.isEmpty {
                                VStack(alignment: .leading, spacing: 14) {
                                    SubtitleTitleText(text: "媒体库")
                                    ForEach(home.libraries) { library in
                                        NavigationLink(destination: LibraryView(api: api, library: library)) {
                                            HStack {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(library.name)
                                                        .font(.headline)
                                                    Text(library.collectionTypeLabel)
                                                        .font(.footnote)
                                                        .foregroundColor(.secondary)
                                                }
                                                Spacer()
                                                CompatibilityIcon(systemName: "chevron.right", fallbackText: ">")
                                                    .foregroundColor(.secondary)
                                            }
                                            .padding(18)
                                            .background(Color.secondary.opacity(0.08))
                                            .cornerRadius(18)
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                    }
                                }
                            }
                        }
                        .padding(20)
                    }
                } else {
                    EmptyStateView(
                        icon: "externaldrive.badge.xmark",
                        title: "没有可展示的数据",
                        message: "请确认 Jellyfin 服务器可访问，或稍后重试。"
                    )
                }
            }
            .platformNavigationTitle("首页")
        }
        .singleColumnNavigationStyle()
        .onAppear {
            viewModel.loadIfNeeded()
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

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                SectionTitleText(text: session.serverName)
                Spacer()
                Button("刷新") {
                    viewModel.load()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            Text("已连接到 \(session.baseURL.absoluteString)\n当前用户：\(session.username)")
                .font(.footnote)
                .foregroundColor(Color.white.opacity(0.9))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.blue.opacity(0.85), Color.green.opacity(0.55)]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(26)
        .foregroundColor(.white)
    }
}

struct LibraryView: View {
    let api: JellyfinAPI
    let library: MediaLibrary
    @ObservedObject private var viewModel: LibraryViewModel

    init(api: JellyfinAPI, library: MediaLibrary) {
        self.api = api
        self.library = library
        _viewModel = ObservedObject(wrappedValue: LibraryViewModel(api: api, library: library))
    }

    var body: some View {
        PlatformScrollableContainer {
            if viewModel.isLoading && viewModel.items.isEmpty {
                LoadingMessageView(message: "正在读取 \(library.name)…")
                    .padding(.top, 40)
            } else if viewModel.items.isEmpty {
                EmptyStateView(icon: "film", title: "媒体库为空", message: "这里还没有可显示的内容。")
                    .padding(.top, 40)
            } else {
                PosterGrid(items: viewModel.items) { item in
                    NavigationLink(destination: MediaDetailView(api: api, itemID: item.id)) {
                        PosterCard(item: item, api: api)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(20)
            }
        }
        .platformNavigationTitle(library.name)
        .onAppear {
            viewModel.loadIfNeeded()
        }
        .singleColumnNavigationStyle()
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

struct SearchView: View {
    let api: JellyfinAPI
    @ObservedObject private var viewModel: SearchViewModel
    @State private var query = ""

    init(api: JellyfinAPI) {
        self.api = api
        _viewModel = ObservedObject(wrappedValue: SearchViewModel(api: api))
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    TextField("输入片名、剧名或单集名称", text: $query)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    Button("搜索") {
                        viewModel.search(text: query)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .padding(20)

                PlatformScrollableContainer {
                    if query.isEmpty {
                        EmptyStateView(icon: "magnifyingglass", title: "搜索媒体库", message: "输入片名、剧名或单集名称开始搜索。")
                            .padding(.top, 60)
                    } else if viewModel.isLoading {
                        LoadingMessageView(message: "正在搜索…")
                            .padding(.top, 60)
                    } else if viewModel.results.isEmpty {
                        EmptyStateView(icon: "text.magnifyingglass", title: "没有找到结果", message: "试试更短的关键词，或切换到英文原名。")
                            .padding(.top, 60)
                    } else {
                        PosterGrid(items: viewModel.results) { item in
                            NavigationLink(destination: MediaDetailView(api: api, itemID: item.id)) {
                                PosterCard(item: item, api: api)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .padding(20)
                    }
                }
            }
            .platformNavigationTitle("搜索")
        }
        .singleColumnNavigationStyle()
        .alert(isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Alert(
                title: Text("搜索失败"),
                message: Text(viewModel.errorMessage ?? ""),
                dismissButton: .default(Text("知道了"))
            )
        }
    }
}
