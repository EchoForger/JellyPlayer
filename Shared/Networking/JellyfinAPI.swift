//
//  JellyfinAPI.swift
//  Shared
//

import Foundation
import Security

final class JellyfinAPI {
    private let urlSession = URLSession(configuration: .default)
    private let decoder = JSONDecoder()
    private let deviceID = UUID().uuidString
    private var session: JellyfinSession?

    func updateSession(_ session: JellyfinSession?) {
        self.session = session
    }

    func authenticate(serverURL: String, username: String, password: String, completion: @escaping (Result<JellyfinSession, Error>) -> Void) {
        resolveServerURL(from: serverURL) { [weak self] result in
            guard let self = self else { return }

            switch result {
            case .success(let baseURL):
                self.authenticateUser(baseURL: baseURL, username: username, password: password) { authResult in
                    switch authResult {
                    case .success(let auth):
                        self.request(
                            path: "/System/Info/Public",
                            baseURL: baseURL,
                            requiresAuth: false,
                            responseType: PublicSystemInfoDTO.self
                        ) { infoResult in
                            switch infoResult {
                            case .success(let publicInfo):
                                let tokenKey = "jellyfin.\(auth.user.id).\(baseURL.host ?? "server")"
                                let session = JellyfinSession(
                                    serverName: publicInfo.serverName ?? "Jellyfin",
                                    baseURL: baseURL,
                                    userID: auth.user.id,
                                    username: auth.user.name ?? username,
                                    accessToken: auth.accessToken,
                                    tokenKey: tokenKey
                                )
                                self.session = session
                                completion(.success(session))
                            case .failure(let error):
                                completion(.failure(error))
                            }
                        }
                    case .failure(let error):
                        completion(.failure(error))
                    }
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func fetchHome(completion: @escaping (Result<HomePayload, Error>) -> Void) {
        guard let session = session else {
            completion(.failure(JellyfinError.invalidInput("请先登录 Jellyfin")))
            return
        }

        let group = DispatchGroup()
        var resumeItems: [MediaItem] = []
        var nextUpItems: [MediaItem] = []
        var latestMovies: [MediaItem] = []
        var latestEpisodes: [MediaItem] = []
        var libraries: [MediaLibrary] = []
        var firstError: Error?

        group.enter()
        fetchResumeItems(userID: session.userID) {
            if case .success(let items) = $0 { resumeItems = items }
            if case .failure(let error) = $0, firstError == nil { firstError = error }
            group.leave()
        }

        group.enter()
        fetchNextUpItems(userID: session.userID) {
            if case .success(let items) = $0 { nextUpItems = items }
            if case .failure(let error) = $0, firstError == nil { firstError = error }
            group.leave()
        }

        group.enter()
        fetchLatestItems(userID: session.userID, includeType: .movie) {
            if case .success(let items) = $0 { latestMovies = items }
            if case .failure(let error) = $0, firstError == nil { firstError = error }
            group.leave()
        }

        group.enter()
        fetchLatestItems(userID: session.userID, includeType: .episode) {
            if case .success(let items) = $0 { latestEpisodes = items }
            if case .failure(let error) = $0, firstError == nil { firstError = error }
            group.leave()
        }

        group.enter()
        fetchLibraries(userID: session.userID) {
            if case .success(let result) = $0 { libraries = result }
            if case .failure(let error) = $0, firstError == nil { firstError = error }
            group.leave()
        }

        group.notify(queue: .main) {
            if let error = firstError,
               resumeItems.isEmpty && nextUpItems.isEmpty && latestMovies.isEmpty && latestEpisodes.isEmpty && libraries.isEmpty {
                completion(.failure(error))
            } else {
                completion(.success(HomePayload(
                    resumeItems: resumeItems,
                    nextUpItems: nextUpItems,
                    latestMovies: latestMovies,
                    latestEpisodes: latestEpisodes,
                    libraries: libraries
                )))
            }
        }
    }

    func fetchItems(parentID: String, includeTypes: [MediaItemType], completion: @escaping (Result<[MediaItem], Error>) -> Void) {
        guard let session = session else {
            completion(.failure(JellyfinError.invalidInput("请先登录 Jellyfin")))
            return
        }

        var query = baseFieldsQueryItems(userID: session.userID)
        query.append(URLQueryItem(name: "ParentId", value: parentID))
        query.append(URLQueryItem(name: "Recursive", value: "true"))
        query.append(URLQueryItem(name: "Limit", value: "120"))
        query.append(URLQueryItem(name: "SortBy", value: "SortName"))
        if !includeTypes.isEmpty {
            query.append(URLQueryItem(name: "IncludeItemTypes", value: includeTypes.map { $0.rawValue }.joined(separator: ",")))
        }

        request(path: "/Users/\(session.userID)/Items", queryItems: query, responseType: ItemsResponseDTO.self) { result in
            switch result {
            case .success(let response):
                completion(.success(response.items.map { $0.asMediaItem }))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func search(term: String, completion: @escaping (Result<[MediaItem], Error>) -> Void) {
        guard let session = session else {
            completion(.failure(JellyfinError.invalidInput("请先登录 Jellyfin")))
            return
        }

        var query = baseFieldsQueryItems(userID: session.userID)
        query.append(URLQueryItem(name: "SearchTerm", value: term))
        query.append(URLQueryItem(name: "Recursive", value: "true"))
        query.append(URLQueryItem(name: "IncludeItemTypes", value: "Movie,Series,Episode,Video"))
        query.append(URLQueryItem(name: "Limit", value: "60"))

        request(path: "/Users/\(session.userID)/Items", queryItems: query, responseType: ItemsResponseDTO.self) { result in
            switch result {
            case .success(let response):
                completion(.success(response.items.map { $0.asMediaItem }))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func fetchDetail(itemID: String, completion: @escaping (Result<MediaDetail, Error>) -> Void) {
        guard let session = session else {
            completion(.failure(JellyfinError.invalidInput("请先登录 Jellyfin")))
            return
        }

        var query = baseFieldsQueryItems(userID: session.userID)
        query.append(URLQueryItem(name: "Ids", value: itemID))

        request(path: "/Users/\(session.userID)/Items", queryItems: query, responseType: ItemsResponseDTO.self) { result in
            switch result {
            case .success(let response):
                if let item = response.items.first {
                    completion(.success(item.asMediaDetail))
                } else {
                    completion(.failure(JellyfinError.invalidResponse("未找到该媒体条目")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func fetchEpisodes(for seriesID: String, completion: @escaping (Result<[MediaItem], Error>) -> Void) {
        guard let session = session else {
            completion(.failure(JellyfinError.invalidInput("请先登录 Jellyfin")))
            return
        }

        var query = baseFieldsQueryItems(userID: session.userID)
        query.append(URLQueryItem(name: "ParentId", value: seriesID))
        query.append(URLQueryItem(name: "Recursive", value: "true"))
        query.append(URLQueryItem(name: "IncludeItemTypes", value: "Episode"))
        query.append(URLQueryItem(name: "SortBy", value: "ParentIndexNumber,IndexNumber"))
        query.append(URLQueryItem(name: "Limit", value: "200"))

        request(path: "/Users/\(session.userID)/Items", queryItems: query, responseType: ItemsResponseDTO.self) { result in
            switch result {
            case .success(let response):
                completion(.success(response.items.map { $0.asMediaItem }))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func preparePlaybackURL(for item: MediaItem, completion: @escaping (Result<URL, Error>) -> Void) {
        guard let session = session else {
            completion(.failure(JellyfinError.invalidInput("请先登录 Jellyfin")))
            return
        }
        guard item.type.isPlayable else {
            completion(.failure(JellyfinError.invalidResponse("当前媒体类型暂不支持直接播放")))
            return
        }

        requestPlaybackInfo(for: item) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let response):
                if let url = self.playbackURL(from: response, fallbackItem: item, session: session) {
                    completion(.success(url))
                } else {
                    self.fetchPlaybackItem(itemID: item.id) { fallbackResult in
                        switch fallbackResult {
                        case .success(let refreshedItem):
                            if let url = self.makePlaybackURL(for: refreshedItem, session: session) {
                                completion(.success(url))
                            } else {
                                completion(.failure(JellyfinError.invalidResponse("服务器没有返回可播放的媒体源")))
                            }
                        case .failure(let error):
                            completion(.failure(error))
                        }
                    }
                }
            case .failure(let error):
                self.fetchPlaybackItem(itemID: item.id) { fallbackResult in
                    switch fallbackResult {
                    case .success(let refreshedItem):
                        if let url = self.makePlaybackURL(for: refreshedItem, session: session) {
                            completion(.success(url))
                        } else {
                            completion(.failure(error))
                        }
                    case .failure:
                        completion(.failure(error))
                    }
                }
            }
        }
    }

    func imageURL(for item: MediaItem, kind: ArtworkKind) -> URL? {
        guard let session = session else { return nil }

        let imagePath: String
        let tag: String?
        switch kind {
        case .primary:
            imagePath = "Items/\(item.id)/Images/Primary"
            tag = item.primaryImageTag
        case .backdrop:
            imagePath = "Items/\(item.id)/Images/Backdrop/0"
            tag = item.backdropImageTag
        }

        var components = URLComponents(url: session.baseURL.appendingPathComponent(imagePath), resolvingAgainstBaseURL: false)
        var queryItems = [
            URLQueryItem(name: "api_key", value: session.accessToken),
            URLQueryItem(name: "quality", value: "90")
        ]
        if let tag = tag {
            queryItems.append(URLQueryItem(name: "tag", value: tag))
        }
        components?.queryItems = queryItems
        return components?.url
    }

    private func resolveServerURL(from rawValue: String, completion: @escaping (Result<URL, Error>) -> Void) {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.failure(JellyfinError.invalidInput("请输入服务器地址")))
            return
        }

        let candidates: [String]
        if trimmed.contains("://") {
            candidates = [trimmed]
        } else {
            if shouldPreferHTTP(for: trimmed) {
                candidates = ["http://\(trimmed)", "https://\(trimmed)"]
            } else {
                candidates = ["https://\(trimmed)", "http://\(trimmed)"]
            }
        }

        tryNextServerCandidate(candidates, index: 0, lastError: nil, completion: completion)
    }

    private func tryNextServerCandidate(_ candidates: [String], index: Int, lastError: Error?, completion: @escaping (Result<URL, Error>) -> Void) {
        if index >= candidates.count {
            completion(.failure(lastError ?? JellyfinError.invalidInput("无法连接到该服务器")))
            return
        }

        guard let baseURL = URL(string: stripTrailingSlash(candidates[index])) else {
            tryNextServerCandidate(candidates, index: index + 1, lastError: lastError, completion: completion)
            return
        }

        request(
            path: "/System/Info/Public",
            baseURL: baseURL,
            requiresAuth: false,
            responseType: PublicSystemInfoDTO.self
        ) { [weak self] result in
            switch result {
            case .success:
                completion(.success(baseURL))
            case .failure(let error):
                self?.tryNextServerCandidate(candidates, index: index + 1, lastError: error, completion: completion)
            }
        }
    }

    private func stripTrailingSlash(_ value: String) -> String {
        var output = value
        while output.hasSuffix("/") {
            output.removeLast()
        }
        return output
    }

    private func shouldPreferHTTP(for rawValue: String) -> Bool {
        let lowercased = rawValue.lowercased()
        if lowercased.hasPrefix("localhost") || lowercased.contains(".local") {
            return true
        }

        guard let host = URL(string: "http://\(rawValue)")?.host?.lowercased() else {
            return false
        }

        if host == "localhost" || host == "127.0.0.1" || host == "::1" {
            return true
        }
        if host.hasPrefix("192.168.") || host.hasPrefix("10.") {
            return true
        }
        if host.hasPrefix("172.") {
            let components = host.split(separator: ".")
            if components.count > 1, let second = Int(components[1]), (16...31).contains(second) {
                return true
            }
        }

        return false
    }

    private func fetchResumeItems(userID: String, completion: @escaping (Result<[MediaItem], Error>) -> Void) {
        request(
            path: "/Users/\(userID)/Items/Resume",
            queryItems: baseFieldsQueryItems(userID: userID) + [URLQueryItem(name: "Limit", value: "12")],
            responseType: ItemsResponseDTO.self
        ) { result in
            switch result {
            case .success(let response):
                completion(.success(response.items.map { $0.asMediaItem }))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func fetchLatestItems(userID: String, includeType: MediaItemType, completion: @escaping (Result<[MediaItem], Error>) -> Void) {
        request(
            path: "/Users/\(userID)/Items/Latest",
            queryItems: baseFieldsQueryItems(userID: userID) + [
                URLQueryItem(name: "IncludeItemTypes", value: includeType.rawValue),
                URLQueryItem(name: "Limit", value: "18")
            ],
            responseType: [ItemDTO].self
        ) { result in
            switch result {
            case .success(let items):
                completion(.success(items.map { $0.asMediaItem }))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func fetchNextUpItems(userID: String, completion: @escaping (Result<[MediaItem], Error>) -> Void) {
        request(
            path: "/Shows/NextUp",
            queryItems: baseFieldsQueryItems(userID: userID) + [
                URLQueryItem(name: "Limit", value: "12")
            ],
            responseType: ItemsResponseDTO.self
        ) { result in
            switch result {
            case .success(let response):
                completion(.success(response.items.map { $0.asMediaItem }))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func fetchLibraries(userID: String, completion: @escaping (Result<[MediaLibrary], Error>) -> Void) {
        request(
            path: "/Users/\(userID)/Views",
            queryItems: baseFieldsQueryItems(userID: userID),
            responseType: ItemsResponseDTO.self
        ) { result in
            switch result {
            case .success(let response):
                let libraries = response.items.map {
                    MediaLibrary(id: $0.id, name: $0.name, collectionType: $0.collectionType, type: $0.type)
                }
                completion(.success(libraries))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func fetchPlaybackItem(itemID: String, completion: @escaping (Result<MediaItem, Error>) -> Void) {
        guard let session = session else {
            completion(.failure(JellyfinError.invalidInput("请先登录 Jellyfin")))
            return
        }

        var query = baseFieldsQueryItems(userID: session.userID)
        query.append(URLQueryItem(name: "Ids", value: itemID))

        request(path: "/Users/\(session.userID)/Items", queryItems: query, responseType: ItemsResponseDTO.self) { result in
            switch result {
            case .success(let response):
                if let item = response.items.first?.asMediaItem {
                    completion(.success(item))
                } else {
                    completion(.failure(JellyfinError.invalidResponse("未找到可播放媒体源")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func requestPlaybackInfo(for item: MediaItem, completion: @escaping (Result<PlaybackInfoResponseDTO, Error>) -> Void) {
        guard let session = session else {
            completion(.failure(JellyfinError.invalidInput("请先登录 Jellyfin")))
            return
        }

        let payload: [String: Any] = [
            "UserId": session.userID,
            "MaxStreamingBitrate": 12_000_000,
            "MaxAudioChannels": 2,
            "EnableDirectPlay": true,
            "EnableDirectStream": true,
            "EnableTranscoding": true,
            "AllowVideoStreamCopy": true,
            "AllowAudioStreamCopy": true,
            "AutoOpenLiveStream": true,
            "MediaSourceId": item.mediaSourceID as Any
        ]

        do {
            let body = try JSONSerialization.data(withJSONObject: payload, options: [])
            request(
                path: "/Items/\(item.id)/PlaybackInfo",
                method: "POST",
                body: body,
                responseType: PlaybackInfoResponseDTO.self
            ) { result in
                completion(result)
            }
        } catch {
            completion(.failure(error))
        }
    }

    private func authenticateUser(baseURL: URL, username: String, password: String, completion: @escaping (Result<AuthenticationResponseDTO, Error>) -> Void) {
        do {
            let payload = ["Username": username, "Pw": password]
            let body = try JSONSerialization.data(withJSONObject: payload, options: [])
            request(
                path: "/Users/AuthenticateByName",
                method: "POST",
                body: body,
                baseURL: baseURL,
                requiresAuth: false,
                responseType: AuthenticationResponseDTO.self,
                completion: completion
            )
        } catch {
            completion(.failure(error))
        }
    }

    private func baseFieldsQueryItems(userID: String) -> [URLQueryItem] {
        [
            URLQueryItem(name: "UserId", value: userID),
            URLQueryItem(name: "Fields", value: "Overview,Genres,People,PrimaryImageAspectRatio,BackdropImageTags,ImageTags,ParentIndexNumber,IndexNumber,UserData,RunTimeTicks,ProductionYear,MediaSources")
        ]
    }

    private func makePlaybackURL(for item: MediaItem, session: JellyfinSession) -> URL? {
        let container = item.mediaContainer?.lowercased()
        let mediaSourceID = item.mediaSourceID

        if isAVPlayerNativeContainer(container) {
            return buildURL(
                session: session,
                path: "Videos/\(item.id)/stream.\(container ?? "mp4")",
                queryItems: [
                    URLQueryItem(name: "static", value: "true"),
                    URLQueryItem(name: "api_key", value: session.accessToken),
                    URLQueryItem(name: "deviceId", value: deviceID),
                    URLQueryItem(name: "mediaSourceId", value: mediaSourceID)
                ]
            )
        }

        return buildURL(
            session: session,
            path: "Videos/\(item.id)/master.m3u8",
            queryItems: [
                URLQueryItem(name: "api_key", value: session.accessToken),
                URLQueryItem(name: "deviceId", value: deviceID),
                URLQueryItem(name: "mediaSourceId", value: mediaSourceID),
                URLQueryItem(name: "VideoCodec", value: "h264"),
                URLQueryItem(name: "AudioCodec", value: "aac"),
                URLQueryItem(name: "MaxStreamingBitrate", value: "12000000")
            ]
        )
    }

    private func playbackURL(from response: PlaybackInfoResponseDTO, fallbackItem: MediaItem, session: JellyfinSession) -> URL? {
        guard let source = response.mediaSources?.first else {
            return makePlaybackURL(for: fallbackItem, session: session)
        }

        if let transcodingURL = source.transcodingURL,
           let url = authenticatedPlaybackURL(from: transcodingURL, session: session) {
            print("JellyPlayer playback selected transcoding url:", url.absoluteString)
            return url
        }

        if let directStreamURL = source.directStreamURL,
           let url = authenticatedPlaybackURL(from: directStreamURL, session: session) {
            print("JellyPlayer playback selected direct stream url:", url.absoluteString)
            return url
        }

        if let path = source.path,
           source.supportsDirectPlay == true,
           isAVPlayerNativeContainer(source.container?.lowercased()),
           let url = authenticatedPlaybackURL(from: path, session: session) {
            print("JellyPlayer playback selected direct play path:", url.absoluteString)
            return url
        }

        return makePlaybackURL(for: fallbackItem, session: session)
    }

    private func buildURL(session: JellyfinSession, path: String, queryItems: [URLQueryItem]) -> URL? {
        var components = URLComponents(url: session.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.queryItems = queryItems.filter { item in
            item.value != nil && item.value?.isEmpty == false
        }
        return components?.url
    }

    private func isAVPlayerNativeContainer(_ container: String?) -> Bool {
        guard let container = container else { return false }
        return ["mp4", "m4v", "mov"].contains(container)
    }

    private func authenticatedPlaybackURL(from rawPath: String, session: JellyfinSession) -> URL? {
        let url: URL
        if let absoluteURL = URL(string: rawPath), absoluteURL.scheme != nil {
            url = absoluteURL
        } else {
            let normalizedPath = rawPath.hasPrefix("/") ? String(rawPath.dropFirst()) : rawPath
            url = session.baseURL.appendingPathComponent(normalizedPath)
        }

        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }

        var queryItems = components.queryItems ?? []
        if !queryItems.contains(where: { $0.name.lowercased() == "api_key" }) {
            queryItems.append(URLQueryItem(name: "api_key", value: session.accessToken))
        }
        if !queryItems.contains(where: { $0.name.lowercased() == "deviceid" }) {
            queryItems.append(URLQueryItem(name: "deviceId", value: deviceID))
        }
        components.queryItems = queryItems
        return components.url
    }

    private func request<T: Decodable>(
        path: String,
        method: String = "GET",
        queryItems: [URLQueryItem] = [],
        body: Data? = nil,
        baseURL: URL? = nil,
        requiresAuth: Bool = true,
        responseType: T.Type,
        completion: @escaping (Result<T, Error>) -> Void
    ) {
        let resolvedBaseURL: URL
        if let baseURL = baseURL {
            resolvedBaseURL = baseURL
        } else if let session = session {
            resolvedBaseURL = session.baseURL
        } else {
            completion(.failure(JellyfinError.invalidInput("请先登录 Jellyfin")))
            return
        }

        let normalizedPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        guard var components = URLComponents(url: resolvedBaseURL.appendingPathComponent(normalizedPath), resolvingAgainstBaseURL: false) else {
            completion(.failure(JellyfinError.invalidInput("无效的请求地址")))
            return
        }
        components.queryItems = queryItems.isEmpty ? nil : queryItems

        guard let url = components.url else {
            completion(.failure(JellyfinError.invalidInput("无法生成请求链接")))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(authorizationHeaderValue(), forHTTPHeaderField: "X-Emby-Authorization")

        if requiresAuth, let session = session {
            request.setValue(session.accessToken, forHTTPHeaderField: "X-Emby-Token")
        }

        let task = urlSession.dataTask(with: request) { [weak self] data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let response = response as? HTTPURLResponse, let data = data else {
                completion(.failure(JellyfinError.invalidResponse("服务器没有返回有效响应")))
                return
            }
            guard (200..<300).contains(response.statusCode) else {
                let message = String(data: data, encoding: .utf8)
                completion(.failure(JellyfinError.serverError(response.statusCode, message)))
                return
            }

            do {
                guard let self = self else { return }
                let value = try self.decoder.decode(T.self, from: data)
                completion(.success(value))
            } catch {
                completion(.failure(JellyfinError.decoding(error)))
            }
        }
        task.resume()
    }

    private func authorizationHeaderValue() -> String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "MediaBrowser Client=\"JellyPlayer\", Device=\"Apple Device\", DeviceId=\"\(deviceID)\", Version=\"\(version)\""
    }
}

enum JellyfinError: LocalizedError {
    case invalidInput(String)
    case invalidResponse(String)
    case serverError(Int, String?)
    case decoding(Error)
    case keychain(OSStatus)

    var errorDescription: String? {
        switch self {
        case .invalidInput(let message), .invalidResponse(let message):
            return message
        case .serverError(let code, let message):
            if let message = message, !message.isEmpty {
                return "服务器返回错误 \(code)：\(message)"
            }
            return "服务器返回错误 \(code)"
        case .decoding:
            return "服务器响应结构无法识别"
        case .keychain:
            return "无法保存登录凭据"
        }
    }

    static func readableMessage(for error: Error) -> String {
        if let jellyfinError = error as? JellyfinError {
            return jellyfinError.errorDescription ?? "发生未知错误"
        }

        if let urlError = error as? URLError {
            switch urlError.code {
            case .cannotFindHost, .dnsLookupFailed:
                return "找不到服务器主机，请检查地址是否填写正确。"
            case .cannotConnectToHost:
                return "已找到服务器地址，但无法建立连接。请确认 Jellyfin 已启动，并且正在监听这个端口。"
            case .timedOut:
                return "连接服务器超时，请检查 Jellyfin 是否正在运行，或稍后重试。"
            case .notConnectedToInternet:
                return "当前网络不可用，请检查网络连接。"
            case .appTransportSecurityRequiresSecureConnection:
                return "当前连接被系统安全策略拦截，请尝试使用 http:// 或 https:// 完整地址。"
            default:
                break
            }
        }

        return error.localizedDescription
    }
}

struct SessionStore {
    private let key = "jellyplayer.stored.session"

    func load() -> StoredSession? {
        guard let data = UserDefaults.standard.data(forKey: key) else {
            return nil
        }
        return try? JSONDecoder().decode(StoredSession.self, from: data)
    }

    func save(_ session: StoredSession) {
        if let data = try? JSONEncoder().encode(session) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}

struct KeychainStore {
    func saveToken(_ token: String, for key: String) throws {
        let data = Data(token.utf8)
        deleteToken(for: key)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw JellyfinError.keychain(status)
        }
    }

    func readToken(for key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let token = String(data: data, encoding: .utf8) else {
            return nil
        }
        return token
    }

    func deleteToken(for key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}

struct PublicSystemInfoDTO: Decodable {
    let serverName: String?

    enum CodingKeys: String, CodingKey {
        case serverName = "ServerName"
    }
}

struct AuthenticationResponseDTO: Decodable {
    let accessToken: String
    let user: UserDTO

    enum CodingKeys: String, CodingKey {
        case accessToken = "AccessToken"
        case user = "User"
    }
}

struct PlaybackInfoResponseDTO: Decodable {
    let mediaSources: [MediaSourceDTO]?
    let playSessionID: String?

    enum CodingKeys: String, CodingKey {
        case mediaSources = "MediaSources"
        case playSessionID = "PlaySessionId"
    }
}

struct UserDTO: Decodable {
    let id: String
    let name: String?

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
    }
}

struct ItemsResponseDTO: Decodable {
    let items: [ItemDTO]

    enum CodingKeys: String, CodingKey {
        case items = "Items"
    }
}

struct ItemDTO: Decodable {
    let id: String
    let name: String
    let typeRawValue: String
    let overview: String?
    let productionYear: Int?
    let runTimeTicks: Int64?
    let genres: [String]?
    let people: [PersonDTO]?
    let imageTags: ImageTagsDTO?
    let backdropImageTags: [String]?
    let userData: UserDataDTO?
    let collectionType: String?
    let parentIndexNumber: Int?
    let indexNumber: Int?
    let mediaSources: [MediaSourceDTO]?

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
        case typeRawValue = "Type"
        case overview = "Overview"
        case productionYear = "ProductionYear"
        case runTimeTicks = "RunTimeTicks"
        case genres = "Genres"
        case people = "People"
        case imageTags = "ImageTags"
        case backdropImageTags = "BackdropImageTags"
        case userData = "UserData"
        case collectionType = "CollectionType"
        case parentIndexNumber = "ParentIndexNumber"
        case indexNumber = "IndexNumber"
        case mediaSources = "MediaSources"
    }

    var type: MediaItemType {
        MediaItemType(rawValue: typeRawValue)
    }

    var asMediaItem: MediaItem {
        MediaItem(
            id: id,
            name: name,
            type: type,
            overview: overview,
            productionYear: productionYear,
            runtimeTicks: runTimeTicks,
            playedPercentage: userData?.playedPercentage,
            primaryImageTag: imageTags?.primary,
            backdropImageTag: backdropImageTags?.first,
            parentIndexNumber: parentIndexNumber,
            indexNumber: indexNumber,
            mediaSourceID: mediaSources?.first?.id,
            mediaContainer: mediaSources?.first?.container
        )
    }

    var asMediaDetail: MediaDetail {
        MediaDetail(
            id: id,
            name: name,
            type: type,
            overview: overview,
            productionYear: productionYear,
            runtimeTicks: runTimeTicks,
            genres: genres ?? [],
            people: (people ?? []).map { Person(name: $0.name, role: $0.role) },
            primaryImageTag: imageTags?.primary,
            backdropImageTag: backdropImageTags?.first,
            parentIndexNumber: parentIndexNumber,
            indexNumber: indexNumber
        )
    }
}

struct UserDataDTO: Decodable {
    let playedPercentage: Double?

    enum CodingKeys: String, CodingKey {
        case playedPercentage = "PlayedPercentage"
    }
}

struct ImageTagsDTO: Decodable {
    let primary: String?

    enum CodingKeys: String, CodingKey {
        case primary = "Primary"
    }
}

struct PersonDTO: Decodable {
    let name: String
    let role: String?

    enum CodingKeys: String, CodingKey {
        case name = "Name"
        case role = "Role"
    }
}

struct MediaSourceDTO: Decodable {
    let id: String?
    let container: String?
    let directStreamURL: String?
    let transcodingURL: String?
    let path: String?
    let supportsDirectPlay: Bool?
    let supportsDirectStream: Bool?
    let supportsTranscoding: Bool?

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case container = "Container"
        case directStreamURL = "DirectStreamUrl"
        case transcodingURL = "TranscodingUrl"
        case path = "Path"
        case supportsDirectPlay = "SupportsDirectPlay"
        case supportsDirectStream = "SupportsDirectStream"
        case supportsTranscoding = "SupportsTranscoding"
    }
}
