//
//  JellyfinModels.swift
//  Shared
//

import Foundation

enum StorageSchemaVersion {
    static let session = 1
    static let loginDraft = 1
    static let preferences = 1
    static let servers = 1
    static let recentUsers = 1
}

struct CurrentSession: Codable {
    let serverName: String
    let serverID: String
    let baseURL: URL
    let userID: String
    let username: String
    let accessToken: String
    let tokenKey: String

    var storedSession: StoredSession {
        StoredSession(
            serverName: serverName,
            serverID: serverID,
            baseURL: baseURL,
            userID: userID,
            username: username,
            tokenKey: tokenKey
        )
    }
}

struct StoredSession: Codable {
    let serverName: String
    let serverID: String
    let baseURL: URL
    let userID: String
    let username: String
    let tokenKey: String

    var isComplete: Bool {
        !serverName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !serverID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !userID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !tokenKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        baseURL.scheme?.isEmpty == false &&
        baseURL.host?.isEmpty == false
    }

    func withToken(_ accessToken: String) -> CurrentSession {
        CurrentSession(
            serverName: serverName,
            serverID: serverID,
            baseURL: baseURL,
            userID: userID,
            username: username,
            accessToken: accessToken,
            tokenKey: tokenKey
        )
    }
}

struct StoredServer: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let baseURL: URL
    let lastLoginAt: Date

    static func makeID(from baseURL: URL) -> String {
        let components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        let scheme = components?.scheme?.lowercased() ?? "server"
        let host = components?.host?.lowercased() ?? baseURL.absoluteString.lowercased()
        let port = components?.port.map(String.init) ?? ""
        let path = components?.path
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .replacingOccurrences(of: "/", with: "-") ?? ""

        return [scheme, host, port, path]
            .filter { !$0.isEmpty }
            .joined(separator: "-")
    }
}

struct RecentUserLogin: Codable, Identifiable, Equatable {
    let id: String
    let serverID: String
    let userID: String
    let username: String
    let lastLoginAt: Date

    init(serverID: String, userID: String, username: String, lastLoginAt: Date) {
        self.id = "\(serverID):\(userID)"
        self.serverID = serverID
        self.userID = userID
        self.username = username
        self.lastLoginAt = lastLoginAt
    }
}

struct HomePayload {
    let resumeItems: [MediaItem]
    let nextUpItems: [MediaItem]
    let latestMovies: [MediaItem]
    let latestEpisodes: [MediaItem]
    let libraries: [MediaLibrary]
}

struct LoginDraft: Codable {
    let serverURL: String
    let username: String
}

enum DefaultPlaybackBehavior: String, Codable {
    case preferOriginalQuality
    case balanceCompatibility
}

enum SubtitlePreference: String, Codable {
    case automatic
    case alwaysOff
}

enum LibraryDisplayMode: String, Codable {
    case grid
    case list
}

enum LibraryPosterStyle: String, Codable {
    case standard
    case wide
}

enum LibrarySortPreference: String, Codable {
    case name
    case recentlyAdded
}

struct AppPreferences: Codable {
    var defaultPlaybackBehavior: DefaultPlaybackBehavior = .preferOriginalQuality
    var allowTranscodeFallback = true
}

struct UserPreferences: Codable {
    let userID: String
    var preferredBitrate: Int?
    var subtitlePreference: SubtitlePreference = .automatic
    var recentSearches: [String] = []
}

struct LibraryPreferences: Codable {
    let userID: String
    let libraryID: String
    var displayMode: LibraryDisplayMode = .grid
    var posterStyle: LibraryPosterStyle = .standard
    var sortPreference: LibrarySortPreference = .name
}

struct PreferencesSnapshot: Codable {
    var app = AppPreferences()
    var users: [String: UserPreferences] = [:]
    var libraries: [String: LibraryPreferences] = [:]
}

struct MediaLibrary: Identifiable {
    let id: String
    let name: String
    let collectionType: String?
    let type: MediaItemType

    var collectionTypeLabel: String {
        switch collectionType?.lowercased() {
        case "movies":
            return "电影库"
        case "tvshows":
            return "剧集库"
        default:
            return type.displayName
        }
    }

    var preferredMediaTypes: [MediaItemType] {
        switch collectionType?.lowercased() {
        case "movies":
            return [.movie]
        case "tvshows":
            return [.series, .episode]
        default:
            return []
        }
    }
}

struct MediaItem: Identifiable, Hashable {
    let id: String
    let name: String
    let type: MediaItemType
    let overview: String?
    let productionYear: Int?
    let runtimeTicks: Int64?
    let playedPercentage: Double?
    let primaryImageTag: String?
    let backdropImageTag: String?
    let parentIndexNumber: Int?
    let indexNumber: Int?
    let mediaSourceID: String?
    let mediaContainer: String?

    var metadataLine: String {
        var parts: [String] = []

        if let productionYear = productionYear {
            parts.append(String(productionYear))
        }
        if let runtimeTicks = runtimeTicks {
            parts.append(runtimeTicks.formattedRuntime)
        }
        if type == .episode, let season = parentIndexNumber, let episode = indexNumber {
            parts.append("S\(season)E\(episode)")
        }
        if let playedPercentage = playedPercentage, playedPercentage > 0 {
            parts.append("进度 \(Int(playedPercentage.rounded()))%")
        }

        return parts.joined(separator: " · ")
    }
}

struct MediaDetail {
    let id: String
    let name: String
    let type: MediaItemType
    let overview: String?
    let productionYear: Int?
    let runtimeTicks: Int64?
    let genres: [String]
    let people: [Person]
    let primaryImageTag: String?
    let backdropImageTag: String?
    let parentIndexNumber: Int?
    let indexNumber: Int?

    var metadataLine: String {
        asMediaItem.metadataLine
    }

    var asMediaItem: MediaItem {
        MediaItem(
            id: id,
            name: name,
            type: type,
            overview: overview,
            productionYear: productionYear,
            runtimeTicks: runtimeTicks,
            playedPercentage: nil,
            primaryImageTag: primaryImageTag,
            backdropImageTag: backdropImageTag,
            parentIndexNumber: parentIndexNumber,
            indexNumber: indexNumber,
            mediaSourceID: nil,
            mediaContainer: nil
        )
    }

    var playableMediaItem: MediaItem? {
        type.isPlayable ? asMediaItem : nil
    }
}

struct Person: Hashable {
    let name: String
    let role: String?
}

enum MediaItemType: Hashable {
    case movie
    case series
    case episode
    case video
    case folder
    case boxSet
    case unknown

    init(rawValue: String) {
        switch rawValue {
        case "Movie": self = .movie
        case "Series": self = .series
        case "Episode": self = .episode
        case "Video": self = .video
        case "Folder": self = .folder
        case "BoxSet": self = .boxSet
        default: self = .unknown
        }
    }

    var rawValue: String {
        switch self {
        case .movie: return "Movie"
        case .series: return "Series"
        case .episode: return "Episode"
        case .video: return "Video"
        case .folder: return "Folder"
        case .boxSet: return "BoxSet"
        case .unknown: return "Unknown"
        }
    }

    var displayName: String {
        switch self {
        case .movie: return "电影"
        case .series: return "剧集"
        case .episode: return "单集"
        case .video: return "视频"
        case .folder: return "文件夹"
        case .boxSet: return "合集"
        case .unknown: return "媒体"
        }
    }

    var isPlayable: Bool {
        self == .movie || self == .episode || self == .video
    }
}

enum ArtworkKind {
    case primary
    case backdrop
}

extension Int64 {
    var formattedRuntime: String {
        let totalSeconds = Int(self / 10_000_000)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        if hours > 0 {
            return "\(hours)小时\(minutes)分钟"
        }
        return "\(minutes)分钟"
    }
}
