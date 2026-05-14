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
                    Label("首页", systemImage: "house.fill")
                }

            SearchView(api: appModel.api)
                .tabItem {
                    Label("搜索", systemImage: "magnifyingglass")
                }

            SettingsView(appModel: appModel, session: session)
                .tabItem {
                    Label("设置", systemImage: "gearshape.fill")
                }
        }
    }
}

struct HomeView: View {
    let api: JellyfinAPI
    let session: JellyfinSession
    @StateObject private var viewModel: HomeViewModel

    init(api: JellyfinAPI, session: JellyfinSession) {
        self.api = api
        self.session = session
        _viewModel = StateObject(wrappedValue: HomeViewModel(api: api))
    }

    var body: some View {
        NavigationView {
            Group {
                if viewModel.isLoading && viewModel.home == nil {
                    ProgressView("正在加载媒体库…")
                } else if let home = viewModel.home {
                    ScrollView {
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
                                    Text("媒体库")
                                        .font(.title3)
                                        .bold()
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
                                                Image(systemName: "chevron.right")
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
            .navigationTitle("首页")
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button("刷新") {
                        viewModel.load()
                    }
                }
            }
        }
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
            Text(session.serverName)
                .font(.title2)
                .bold()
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
    @StateObject private var viewModel: LibraryViewModel

    init(api: JellyfinAPI, library: MediaLibrary) {
        self.api = api
        self.library = library
        _viewModel = StateObject(wrappedValue: LibraryViewModel(api: api, library: library))
    }

    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 16)]

    var body: some View {
        ScrollView {
            if viewModel.isLoading && viewModel.items.isEmpty {
                ProgressView("正在读取 \(library.name)…")
                    .padding(.top, 40)
            } else if viewModel.items.isEmpty {
                EmptyStateView(icon: "film", title: "媒体库为空", message: "这里还没有可显示的内容。")
                    .padding(.top, 40)
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                    ForEach(viewModel.items) { item in
                        NavigationLink(destination: MediaDetailView(api: api, itemID: item.id)) {
                            PosterCard(item: item, api: api)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle(library.name)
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
}

struct SearchView: View {
    let api: JellyfinAPI
    @StateObject private var viewModel: SearchViewModel
    @State private var query = ""

    init(api: JellyfinAPI) {
        self.api = api
        _viewModel = StateObject(wrappedValue: SearchViewModel(api: api))
    }

    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 16)]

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

                ScrollView {
                    if query.isEmpty {
                        EmptyStateView(icon: "magnifyingglass", title: "搜索媒体库", message: "输入片名、剧名或单集名称开始搜索。")
                            .padding(.top, 60)
                    } else if viewModel.isLoading {
                        ProgressView("正在搜索…")
                            .padding(.top, 60)
                    } else if viewModel.results.isEmpty {
                        EmptyStateView(icon: "text.magnifyingglass", title: "没有找到结果", message: "试试更短的关键词，或切换到英文原名。")
                            .padding(.top, 60)
                    } else {
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                            ForEach(viewModel.results) { item in
                                NavigationLink(destination: MediaDetailView(api: api, itemID: item.id)) {
                                    PosterCard(item: item, api: api)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .padding(20)
                    }
                }
            }
            .navigationTitle("搜索")
        }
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
