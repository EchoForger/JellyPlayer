//
//  AppViewModels.swift
//  Shared
//

import SwiftUI
import AVKit
import Security

final class AppModel: ObservableObject {
    @Published var session: CurrentSession?
    @Published var isRestoringSession = true
    @Published var isAuthenticating = false
    @Published var activeErrorMessage: String?

    let api = JellyfinAPI()
    private let sessionStore = SessionSnapshotStore()
    private let keychain = KeychainStore()
    private let loginDraftStore = LoginDraftStore()
    private let serverStore = ServerStore()
    private let recentUsersStore = RecentUsersStore()
    private let preferencesStore = PreferencesStore()

    init() {
        preferencesStore.ensureInitialized()
        restoreSession()
    }

    var preferredLoginDraft: LoginDraft? {
        loginDraftStore.load()
    }

    func restoreSession() {
        defer { isRestoringSession = false }

        guard let storedSession = sessionStore.load() else {
            return
        }

        guard storedSession.isComplete else {
            clearInvalidRestoredSession(storedSession)
            return
        }

        guard let token = keychain.readToken(for: storedSession.tokenKey),
              !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            sessionStore.clear()
            return
        }

        sessionStore.save(storedSession)
        let restoredSession = storedSession.withToken(token)
        session = restoredSession
        api.updateSession(restoredSession)
    }

    func login(serverURL: String, username: String, password: String) {
        isAuthenticating = true

        api.authenticate(serverURL: serverURL, username: username, password: password) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isAuthenticating = false

                switch result {
                case .success(let session):
                    do {
                        try self.keychain.saveToken(session.accessToken, for: session.tokenKey)
                        self.sessionStore.save(session.storedSession)
                        self.loginDraftStore.save(
                            LoginDraft(
                                serverURL: session.baseURL.absoluteString,
                                username: session.username
                            )
                        )
                        self.serverStore.upsert(
                            StoredServer(
                                id: session.serverID,
                                name: session.serverName,
                                baseURL: session.baseURL,
                                lastLoginAt: Date()
                            )
                        )
                        self.recentUsersStore.recordLogin(
                            RecentUserLogin(
                                serverID: session.serverID,
                                userID: session.userID,
                                username: session.username,
                                lastLoginAt: Date()
                            )
                        )
                        self.preferencesStore.ensureUserPreferences(for: session.userID)
                        self.session = session
                        self.api.updateSession(session)
                    } catch {
                        self.activeErrorMessage = JellyfinError.readableMessage(for: error)
                    }
                case .failure(let error):
                    self.activeErrorMessage = JellyfinError.readableMessage(for: error)
                }
            }
        }
    }

    func logout() {
        if let session = session {
            keychain.deleteToken(for: session.tokenKey)
        }
        sessionStore.clear()
        api.updateSession(nil)
        session = nil
    }

    private func clearInvalidRestoredSession(_ storedSession: StoredSession) {
        if !storedSession.tokenKey.isEmpty {
            keychain.deleteToken(for: storedSession.tokenKey)
        }
        sessionStore.clear()
        api.updateSession(nil)
        session = nil
    }
}

struct LoginDraftStore {
    private let key = "jellyplayer.storage.login-draft"
    private let legacyKey = "jellyplayer.login.draft"

    func load() -> LoginDraft? {
        guard let data = UserDefaults.standard.data(forKey: key)
            ?? UserDefaults.standard.data(forKey: legacyKey) else {
            return nil
        }

        if let envelope = try? JSONDecoder().decode(LoginDraftEnvelope.self, from: data) {
            return envelope.draft
        }

        return try? JSONDecoder().decode(LoginDraft.self, from: data)
    }

    func save(_ draft: LoginDraft) {
        let envelope = LoginDraftEnvelope(
            schemaVersion: StorageSchemaVersion.loginDraft,
            draft: draft
        )

        if let data = try? JSONEncoder().encode(envelope) {
            UserDefaults.standard.set(data, forKey: key)
            UserDefaults.standard.removeObject(forKey: legacyKey)
        }
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}

struct SessionSnapshotStore {
    private let key = "jellyplayer.storage.session"
    private let legacyKey = "jellyplayer.stored.session"

    func load() -> StoredSession? {
        guard let data = UserDefaults.standard.data(forKey: key)
            ?? UserDefaults.standard.data(forKey: legacyKey) else {
            return nil
        }

        if let envelope = try? JSONDecoder().decode(SessionSnapshotEnvelope.self, from: data) {
            return envelope.session
        }

        if let legacySession = try? JSONDecoder().decode(LegacyStoredSession.self, from: data) {
            return legacySession.upgraded
        }

        return try? JSONDecoder().decode(StoredSession.self, from: data)
    }

    func save(_ session: StoredSession) {
        let envelope = SessionSnapshotEnvelope(
            schemaVersion: StorageSchemaVersion.session,
            session: session
        )

        if let data = try? JSONEncoder().encode(envelope) {
            UserDefaults.standard.set(data, forKey: key)
            UserDefaults.standard.removeObject(forKey: legacyKey)
        }
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: key)
        UserDefaults.standard.removeObject(forKey: legacyKey)
    }
}

struct ServerStore {
    private let key = "jellyplayer.storage.servers"

    func load() -> [StoredServer] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let envelope = try? JSONDecoder().decode(ServerCatalogEnvelope.self, from: data) else {
            return []
        }

        return envelope.servers.sorted { $0.lastLoginAt > $1.lastLoginAt }
    }

    func upsert(_ server: StoredServer) {
        var servers = load().filter { $0.id != server.id }
        servers.append(server)
        save(servers.sorted { $0.lastLoginAt > $1.lastLoginAt })
    }

    private func save(_ servers: [StoredServer]) {
        let envelope = ServerCatalogEnvelope(
            schemaVersion: StorageSchemaVersion.servers,
            servers: servers
        )

        if let data = try? JSONEncoder().encode(envelope) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

struct RecentUsersStore {
    private let key = "jellyplayer.storage.recent-users"
    private let maxCount = 20

    func load() -> [RecentUserLogin] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let envelope = try? JSONDecoder().decode(RecentUsersEnvelope.self, from: data) else {
            return []
        }

        return envelope.users.sorted { $0.lastLoginAt > $1.lastLoginAt }
    }

    func recordLogin(_ login: RecentUserLogin) {
        var users = load().filter { $0.id != login.id }
        users.append(login)
        let sortedUsers = users
            .sorted { $0.lastLoginAt > $1.lastLoginAt }
            .prefix(maxCount)
        save(Array(sortedUsers))
    }

    private func save(_ users: [RecentUserLogin]) {
        let envelope = RecentUsersEnvelope(
            schemaVersion: StorageSchemaVersion.recentUsers,
            users: users
        )

        if let data = try? JSONEncoder().encode(envelope) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

struct PreferencesStore {
    private let key = "jellyplayer.storage.preferences"

    func load() -> PreferencesSnapshot {
        guard let data = UserDefaults.standard.data(forKey: key),
              let envelope = try? JSONDecoder().decode(PreferencesEnvelope.self, from: data) else {
            return PreferencesSnapshot()
        }

        return envelope.snapshot
    }

    func ensureInitialized() {
        save(load())
    }

    func ensureUserPreferences(for userID: String) {
        var snapshot = load()
        if snapshot.users[userID] == nil {
            snapshot.users[userID] = UserPreferences(userID: userID)
            save(snapshot)
        }
    }

    func updateAppPreferences(_ mutate: (inout AppPreferences) -> Void) {
        var snapshot = load()
        mutate(&snapshot.app)
        save(snapshot)
    }

    func updateUserPreferences(userID: String, _ mutate: (inout UserPreferences) -> Void) {
        var snapshot = load()
        var preferences = snapshot.users[userID] ?? UserPreferences(userID: userID)
        mutate(&preferences)
        snapshot.users[userID] = preferences
        save(snapshot)
    }

    func updateLibraryPreferences(userID: String, libraryID: String, _ mutate: (inout LibraryPreferences) -> Void) {
        var snapshot = load()
        let key = "\(userID):\(libraryID)"
        var preferences = snapshot.libraries[key] ?? LibraryPreferences(userID: userID, libraryID: libraryID)
        mutate(&preferences)
        snapshot.libraries[key] = preferences
        save(snapshot)
    }

    private func save(_ snapshot: PreferencesSnapshot) {
        let envelope = PreferencesEnvelope(
            schemaVersion: StorageSchemaVersion.preferences,
            snapshot: snapshot
        )

        if let data = try? JSONEncoder().encode(envelope) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

struct LoginDraftEnvelope: Codable {
    let schemaVersion: Int
    let draft: LoginDraft
}

struct SessionSnapshotEnvelope: Codable {
    let schemaVersion: Int
    let session: StoredSession
}

struct LegacyStoredSession: Codable {
    let serverName: String
    let baseURL: URL
    let userID: String
    let username: String
    let tokenKey: String

    var upgraded: StoredSession {
        StoredSession(
            serverName: serverName,
            serverID: StoredServer.makeID(from: baseURL),
            baseURL: baseURL,
            userID: userID,
            username: username,
            tokenKey: tokenKey
        )
    }
}

struct ServerCatalogEnvelope: Codable {
    let schemaVersion: Int
    let servers: [StoredServer]
}

struct RecentUsersEnvelope: Codable {
    let schemaVersion: Int
    let users: [RecentUserLogin]
}

struct PreferencesEnvelope: Codable {
    let schemaVersion: Int
    let snapshot: PreferencesSnapshot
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

final class HomeViewModel: ObservableObject {
    @Published var home: HomePayload?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let api: JellyfinAPI
    private var didLoad = false

    init(api: JellyfinAPI) {
        self.api = api
    }

    func loadIfNeeded() {
        guard !didLoad else { return }
        load()
    }

    func load() {
        isLoading = true
        api.fetchHome { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isLoading = false

                switch result {
                case .success(let home):
                    self.home = home
                    self.didLoad = true
                case .failure(let error):
                    self.errorMessage = JellyfinError.readableMessage(for: error)
                }
            }
        }
    }
}

final class LibraryViewModel: ObservableObject {
    @Published var items: [MediaItem] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let api: JellyfinAPI
    private let library: MediaLibrary
    private var didLoad = false

    init(api: JellyfinAPI, library: MediaLibrary) {
        self.api = api
        self.library = library
    }

    func loadIfNeeded() {
        guard !didLoad else { return }
        load()
    }

    private func load() {
        isLoading = true
        api.fetchItems(parentID: library.id, includeTypes: library.preferredMediaTypes) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isLoading = false

                switch result {
                case .success(let items):
                    self.items = items
                    self.didLoad = true
                case .failure(let error):
                    self.errorMessage = JellyfinError.readableMessage(for: error)
                }
            }
        }
    }
}

final class SearchViewModel: ObservableObject {
    @Published var results: [MediaItem] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let api: JellyfinAPI

    init(api: JellyfinAPI) {
        self.api = api
    }

    func search(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            return
        }

        isLoading = true
        api.search(term: trimmed) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isLoading = false

                switch result {
                case .success(let results):
                    self.results = results
                case .failure(let error):
                    self.errorMessage = JellyfinError.readableMessage(for: error)
                }
            }
        }
    }
}

final class MediaDetailViewModel: ObservableObject {
    @Published var detail: MediaDetail?
    @Published var episodes: [MediaItem] = []
    @Published var isLoading = false
    @Published var isPresentingPlayer = false
    @Published var selectedPlayableItem: MediaItem?
    @Published var errorMessage: String?

    private let api: JellyfinAPI
    private let itemID: String
    private var didLoad = false

    var selectedPlaybackCandidate: MediaItem? {
        if let selectedPlayableItem = selectedPlayableItem {
            return selectedPlayableItem
        }
        return detail?.playableMediaItem
    }

    init(api: JellyfinAPI, itemID: String) {
        self.api = api
        self.itemID = itemID
    }

    func loadIfNeeded() {
        guard !didLoad else { return }
        load()
    }

    private func load() {
        isLoading = true
        api.fetchDetail(itemID: itemID) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }

                switch result {
                case .success(let detail):
                    self.detail = detail
                    self.selectedPlayableItem = detail.playableMediaItem
                    if detail.type == .series {
                        self.loadEpisodes()
                    } else {
                        self.isLoading = false
                        self.didLoad = true
                    }
                case .failure(let error):
                    self.isLoading = false
                    self.errorMessage = JellyfinError.readableMessage(for: error)
                }
            }
        }
    }

    private func loadEpisodes() {
        api.fetchEpisodes(for: itemID) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isLoading = false
                self.didLoad = true

                switch result {
                case .success(let episodes):
                    self.episodes = episodes
                case .failure(let error):
                    self.errorMessage = JellyfinError.readableMessage(for: error)
                }
            }
        }
    }
}

final class PlayerViewModel: NSObject, ObservableObject {
    @Published var player: AVPlayer?
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let api: JellyfinAPI
    private let item: MediaItem
    private var didPrepare = false
    private var observedItem: AVPlayerItem?

    init(api: JellyfinAPI, item: MediaItem) {
        self.api = api
        self.item = item
        super.init()
    }

    func prepareIfNeeded() {
        guard !didPrepare else { return }
        isLoading = true
        api.preparePlaybackURL(for: item) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                switch result {
                case .success(let url):
                    let playerItem = AVPlayerItem(url: url)
                    self.installObservers(for: playerItem)
                    let player = AVPlayer(playerItem: playerItem)
                    self.player = player
                    self.isLoading = false
                    self.didPrepare = true
                    player.play()
                case .failure(let error):
                    self.isLoading = false
                    self.errorMessage = JellyfinError.readableMessage(for: error)
                }
            }
        }
    }

    func stop() {
        if let observedItem = observedItem {
            observedItem.removeObserver(self, forKeyPath: #keyPath(AVPlayerItem.status), context: nil)
            NotificationCenter.default.removeObserver(self, name: .AVPlayerItemFailedToPlayToEndTime, object: observedItem)
        }
        observedItem = nil
        player?.pause()
        player = nil
    }

    private func installObservers(for item: AVPlayerItem) {
        observedItem = item
        item.addObserver(self, forKeyPath: #keyPath(AVPlayerItem.status), options: [.new, .initial], context: nil)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handlePlayerItemFailedToPlayToEnd(_:)),
            name: .AVPlayerItemFailedToPlayToEndTime,
            object: item
        )
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        guard keyPath == #keyPath(AVPlayerItem.status),
              let item = object as? AVPlayerItem else {
            return
        }

        DispatchQueue.main.async {
            switch item.status {
            case .readyToPlay:
                self.errorMessage = nil
            case .failed:
                self.isLoading = false
                self.errorMessage = item.error?.localizedDescription ?? "播放器无法识别这个视频流"
            case .unknown:
                break
            @unknown default:
                break
            }
        }
    }

    @objc private func handlePlayerItemFailedToPlayToEnd(_ notification: Notification) {
        DispatchQueue.main.async {
            if let error = notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error {
                self.errorMessage = JellyfinError.readableMessage(for: error)
            } else {
                self.errorMessage = "视频播放失败"
            }
            self.isLoading = false
        }
    }

    deinit {
        stop()
    }
}
