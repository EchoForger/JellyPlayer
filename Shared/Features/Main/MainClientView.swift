//
//  MainClientView.swift
//  Shared
//

import SwiftUI

private enum MainSection: String, CaseIterable, Identifiable {
    case home
    case search
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "首页"
        case .search: return "搜索"
        case .settings: return "设置"
        }
    }

    var iconName: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .settings: return "gearshape.fill"
        }
    }

    var fallbackIcon: String {
        switch self {
        case .home: return "H"
        case .search: return "S"
        case .settings: return "*"
        }
    }
}

struct MainClientView: View {
    @ObservedObject var appModel: AppModel
    let session: JellyfinSession

#if os(macOS)
    @State private var selectedSection: MainSection = .home
#endif

    var body: some View {
#if os(macOS)
        macDashboardShell
#else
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
#endif
    }

#if os(macOS)
    private var macDashboardShell: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [JellyPlayerTheme.backgroundTop, JellyPlayerTheme.backgroundBottom]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .edgesIgnoringSafeArea(.all)

            HStack(spacing: 0) {
                sidebar
                    .frame(width: 252)

                currentSectionView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(20)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 26) {
            JellyPlayerWordmark()
                .padding(.bottom, 4)

            Text("Your media.\nOn every screen.")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundColor(JellyPlayerTheme.mutedText)
                .lineSpacing(4)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(MainSection.allCases) { section in
                    Button(action: {
                        selectedSection = section
                    }) {
                        HStack(spacing: 12) {
                            CompatibilityIcon(systemName: section.iconName, fallbackText: section.fallbackIcon)
                                .foregroundColor(selectedSection == section ? .white : JellyPlayerTheme.mutedText)
                                .frame(width: 18)

                            Text(section.title)
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundColor(selectedSection == section ? .white : JellyPlayerTheme.mutedText)

                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .background(navigationBackground(for: section))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(selectedSection == section ? Color.white.opacity(0.08) : Color.clear, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("当前连接")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(JellyPlayerTheme.mutedText)

                VStack(alignment: .leading, spacing: 8) {
                    Text(session.serverName)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(session.username)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(JellyPlayerTheme.mutedText)
                    Text(session.baseURL.absoluteString)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(JellyPlayerTheme.mutedText)
                        .lineLimit(2)
                }
                .padding(16)
                .panelSurface()
            }

            Spacer()
        }
        .padding(22)
        .panelSurface()
    }

    private func navigationBackground(for section: MainSection) -> some View {
        Group {
            if selectedSection == section {
                LinearGradient(
                    gradient: Gradient(colors: [JellyPlayerTheme.accentStart.opacity(0.95), JellyPlayerTheme.accentEnd.opacity(0.85)]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
            } else {
                JellyPlayerTheme.panel
            }
        }
    }

    private var currentSectionView: some View {
        Group {
            switch selectedSection {
            case .home:
                HomeView(api: appModel.api, session: session, usesDashboardChrome: true)
            case .search:
                SearchView(api: appModel.api, usesDashboardChrome: true)
            case .settings:
                SettingsView(appModel: appModel, session: session, usesDashboardChrome: true)
            }
        }
    }
#endif
}

struct HomeView: View {
    let api: JellyfinAPI
    let session: JellyfinSession
    let usesDashboardChrome: Bool
    @ObservedObject private var viewModel: HomeViewModel
    @State private var selectedHeroItem: MediaItem?
    @State private var isPresentingHeroPlayer = false

    init(api: JellyfinAPI, session: JellyfinSession, usesDashboardChrome: Bool = false) {
        self.api = api
        self.session = session
        self.usesDashboardChrome = usesDashboardChrome
        _viewModel = ObservedObject(wrappedValue: HomeViewModel(api: api))
    }

    var body: some View {
        contentContainer {
            contentBody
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
        .playerPresentation(isPresented: $isPresentingHeroPlayer) {
            if let item = selectedHeroItem {
                PlayerView(api: api, item: item)
            }
        }
    }

    @ViewBuilder
    private var contentBody: some View {
        if viewModel.isLoading && viewModel.home == nil {
            LoadingMessageView(message: "正在加载媒体库…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundColor(.white)
        } else if let home = viewModel.home {
            PlatformScrollableContainer {
                VStack(alignment: .leading, spacing: 28) {
                    heroCard(home: home)

                    if !home.resumeItems.isEmpty {
                        MediaRail(title: "继续观看", items: home.resumeItems, api: api)
                    }

                    if !home.nextUpItems.isEmpty {
                        MediaRail(title: "接下来观看", items: home.nextUpItems, api: api)
                    }

                    if !home.latestMovies.isEmpty {
                        MediaRail(title: "最近添加的电影", items: home.latestMovies, api: api)
                    }

                    if !home.latestEpisodes.isEmpty {
                        MediaRail(title: "最近添加的剧集", items: home.latestEpisodes, api: api)
                    }

                    if !home.libraries.isEmpty {
                        librarySection(home.libraries)
                    }
                }
                .padding(28)
            }
        } else {
            EmptyStateView(
                icon: "externaldrive.badge.xmark",
                title: "没有可展示的数据",
                message: "请确认 Jellyfin 服务器可访问，或稍后重试。"
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func contentContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if usesDashboardChrome {
            VStack(spacing: 0) {
                dashboardTopBar
                content()
            }
            .background(Color.black.opacity(0.2))
            .panelSurface()
        } else {
            NavigationView {
                content()
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [JellyPlayerTheme.backgroundTop, JellyPlayerTheme.backgroundBottom]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            .singleColumnNavigationStyle()
        }
    }

    private var dashboardTopBar: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Home")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text("继续你的媒体旅程")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(JellyPlayerTheme.mutedText)
            }

            Spacer()

            Button("刷新") {
                viewModel.load()
            }
            .buttonStyle(PrimaryButtonStyle())
            .frame(width: 92)
        }
        .padding(.horizontal, 28)
        .padding(.top, 26)
        .padding(.bottom, 18)
    }

    private func heroCard(home: HomePayload) -> some View {
        let featuredItem = home.resumeItems.first ?? home.nextUpItems.first ?? home.latestMovies.first ?? home.latestEpisodes.first
        let featuredArtworkURL: URL?
        if let featuredItem = featuredItem {
            featuredArtworkURL = api.imageURL(for: featuredItem, kind: .backdrop) ?? api.imageURL(for: featuredItem, kind: .primary)
        } else {
            featuredArtworkURL = nil
        }

        return ZStack(alignment: .bottomLeading) {
            RemoteArtworkView(url: featuredArtworkURL)
                .frame(height: 300)
                .overlay(
                    LinearGradient(
                        gradient: Gradient(colors: [Color.black.opacity(0.08), Color.black.opacity(0.86)]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(session.serverName)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.72))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.12))
                        .clipShape(Capsule())

                    Text(featuredItem?.name ?? "JellyPlayer")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(2)

                    Text(featuredHeroSubtitle(for: featuredItem))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.78))
                        .lineLimit(3)

                    HStack(spacing: 12) {
                        Button(action: {
                            if let item = featuredItem {
                                startPlayback(for: item)
                            }
                        }) {
                            Text("继续播放")
                                .frame(width: 130)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(featuredItem == nil || featuredItem?.type.isPlayable != true)

                        Text("已连接 \(session.username)")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color.white.opacity(0.68))
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 10) {
                    heroMetric(title: "继续观看", value: "\(home.resumeItems.count)")
                    heroMetric(title: "接下来观看", value: "\(home.nextUpItems.count)")
                    heroMetric(title: "媒体库", value: "\(home.libraries.count)")
                }
            }
            .padding(28)
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private func featuredHeroSubtitle(for item: MediaItem?) -> String {
        guard let item = item else {
            return "连接你的 Jellyfin 服务器，继续观看、探索最近新增内容，并在 macOS 上用独立窗口播放。"
        }

        if let overview = item.overview, !overview.isEmpty {
            return overview
        }

        if !item.metadataLine.isEmpty {
            return item.metadataLine
        }

        return "从首页继续观看，或进入媒体库查找你想看的内容。"
    }

    private func heroMetric(title: String, value: String) -> some View {
        VStack(alignment: .trailing, spacing: 4) {
            Text(value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Color.white.opacity(0.68))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func librarySection(_ libraries: [MediaLibrary]) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            SubtitleTitleText(text: "媒体库")
            ForEach(libraries) { library in
                NavigationLink(destination: LibraryView(api: api, library: library, usesDashboardChrome: usesDashboardChrome)) {
                    HStack(spacing: 18) {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [JellyPlayerTheme.accentStart.opacity(0.95), JellyPlayerTheme.accentEnd.opacity(0.85)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 56, height: 56)
                            .overlay(
                                CompatibilityIcon(systemName: iconName(for: library), fallbackText: fallbackIcon(for: library))
                                    .foregroundColor(.white)
                            )

                        VStack(alignment: .leading, spacing: 4) {
                            Text(library.name)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text(library.collectionTypeLabel)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(JellyPlayerTheme.mutedText)
                        }

                        Spacer()

                        CompatibilityIcon(systemName: "chevron.right", fallbackText: ">")
                            .foregroundColor(JellyPlayerTheme.mutedText)
                    }
                    .padding(18)
                    .panelSurface()
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }

    private func startPlayback(for item: MediaItem) {
        selectedHeroItem = item
#if os(macOS)
        PlayerWindowCoordinator.shared.presentPlayer(api: api, item: item)
#else
        isPresentingHeroPlayer = true
#endif
    }

    private func iconName(for library: MediaLibrary) -> String {
        switch library.collectionType?.lowercased() {
        case "movies":
            return "film.fill"
        case "tvshows":
            return "tv.fill"
        default:
            return "square.stack.3d.up.fill"
        }
    }

    private func fallbackIcon(for library: MediaLibrary) -> String {
        switch library.collectionType?.lowercased() {
        case "movies":
            return "M"
        case "tvshows":
            return "TV"
        default:
            return "L"
        }
    }
}

struct LibraryView: View {
    let api: JellyfinAPI
    let library: MediaLibrary
    let usesDashboardChrome: Bool
    @ObservedObject private var viewModel: LibraryViewModel

    init(api: JellyfinAPI, library: MediaLibrary, usesDashboardChrome: Bool = false) {
        self.api = api
        self.library = library
        self.usesDashboardChrome = usesDashboardChrome
        _viewModel = ObservedObject(wrappedValue: LibraryViewModel(api: api, library: library))
    }

    var body: some View {
        contentContainer {
            PlatformScrollableContainer {
                if viewModel.isLoading && viewModel.items.isEmpty {
                    LoadingMessageView(message: "正在读取 \(library.name)…")
                        .padding(.top, 40)
                } else if viewModel.items.isEmpty {
                    EmptyStateView(icon: "film", title: "媒体库为空", message: "这里还没有可显示的内容。")
                        .padding(.top, 40)
                } else {
                    VStack(alignment: .leading, spacing: 22) {
                        HStack {
                            SectionTitleText(text: library.name)
                            Spacer()
                            Text("\(viewModel.items.count) 项")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(JellyPlayerTheme.mutedText)
                        }

                        PosterGrid(items: viewModel.items) { item in
                            NavigationLink(destination: MediaDetailView(api: api, itemID: item.id)) {
                                PosterCard(item: item, api: api)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(28)
                }
            }
        }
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

    @ViewBuilder
    private func contentContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if usesDashboardChrome {
            content()
                .background(Color.black.opacity(0.2))
                .panelSurface()
        } else {
            content()
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [JellyPlayerTheme.backgroundTop, JellyPlayerTheme.backgroundBottom]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }
}

struct SearchView: View {
    let api: JellyfinAPI
    let usesDashboardChrome: Bool
    @ObservedObject private var viewModel: SearchViewModel
    @State private var query = ""

    init(api: JellyfinAPI, usesDashboardChrome: Bool = false) {
        self.api = api
        self.usesDashboardChrome = usesDashboardChrome
        _viewModel = ObservedObject(wrappedValue: SearchViewModel(api: api))
    }

    var body: some View {
        contentContainer {
            VStack(spacing: 0) {
                topBar

                PlatformScrollableContainer {
                    if query.isEmpty {
                        EmptyStateView(icon: "magnifyingglass", title: "搜索媒体库", message: "输入片名、剧名或单集名称开始搜索。")
                            .padding(.top, 90)
                    } else if viewModel.isLoading {
                        LoadingMessageView(message: "正在搜索…")
                            .padding(.top, 90)
                    } else if viewModel.results.isEmpty {
                        EmptyStateView(icon: "text.magnifyingglass", title: "没有找到结果", message: "试试更短的关键词，或切换到英文原名。")
                            .padding(.top, 90)
                    } else {
                        VStack(alignment: .leading, spacing: 22) {
                            HStack {
                                SectionTitleText(text: "搜索结果")
                                Spacer()
                                Text("\(viewModel.results.count) 项")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(JellyPlayerTheme.mutedText)
                            }

                            PosterGrid(items: viewModel.results) { item in
                                NavigationLink(destination: MediaDetailView(api: api, itemID: item.id)) {
                                    PosterCard(item: item, api: api)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .padding(28)
                    }
                }
            }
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

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Search")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.white)

            HStack(spacing: 12) {
                HStack(spacing: 10) {
                    CompatibilityIcon(systemName: "magnifyingglass", fallbackText: "S")
                        .foregroundColor(JellyPlayerTheme.mutedText)
                    TextField("输入片名、剧名或单集名称", text: $query)
                        .textFieldStyle(PlainTextFieldStyle())
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(JellyPlayerTheme.panelStrong)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                Button("搜索") {
                    viewModel.search(text: query)
                }
                .buttonStyle(PrimaryButtonStyle())
                .frame(width: 92)
            }
        }
        .padding(28)
    }

    @ViewBuilder
    private func contentContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if usesDashboardChrome {
            content()
                .background(Color.black.opacity(0.2))
                .panelSurface()
        } else {
            NavigationView {
                content()
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [JellyPlayerTheme.backgroundTop, JellyPlayerTheme.backgroundBottom]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        }
    }
}
