//
//  AppViewModels.swift
//  Shared
//

import SwiftUI
import AVKit

final class AppModel: ObservableObject {
    @Published var session: JellyfinSession?
    @Published var isRestoringSession = true
    @Published var isAuthenticating = false
    @Published var activeErrorMessage: String?

    let api = JellyfinAPI()
    private let sessionStore = SessionStore()
    private let keychain = KeychainStore()
    private let loginDraftStore = LoginDraftStore()

    init() {
        restoreSession()
    }

    var preferredLoginDraft: LoginDraft? {
        loginDraftStore.load()
    }

    func restoreSession() {
        defer { isRestoringSession = false }

        guard let storedSession = sessionStore.load(),
              let token = keychain.readToken(for: storedSession.tokenKey) else {
            return
        }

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
                        self.sessionStore.save(session.withoutToken)
                        self.loginDraftStore.save(
                            LoginDraft(
                                serverURL: session.baseURL.absoluteString,
                                username: session.username
                            )
                        )
                        self.session = session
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
}

struct LoginDraftStore {
    private let key = "jellyplayer.login.draft"

    func load() -> LoginDraft? {
        guard let data = UserDefaults.standard.data(forKey: key) else {
            return nil
        }
        return try? JSONDecoder().decode(LoginDraft.self, from: data)
    }

    func save(_ draft: LoginDraft) {
        if let data = try? JSONEncoder().encode(draft) {
            UserDefaults.standard.set(data, forKey: key)
        }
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
