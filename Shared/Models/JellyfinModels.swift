//
//  JellyfinModels.swift
//  Shared
//

import Foundation

struct JellyfinSession: Codable {
    let serverName: String
    let baseURL: URL
    let userID: String
    let username: String
    let accessToken: String
    let tokenKey: String

    var withoutToken: StoredSession {
        StoredSession(
            serverName: serverName,
            baseURL: baseURL,
            userID: userID,
            username: username,
            tokenKey: tokenKey
        )
    }
}

struct StoredSession: Codable {
    let serverName: String
    let baseURL: URL
    let userID: String
    let username: String
    let tokenKey: String

    func withToken(_ accessToken: String) -> JellyfinSession {
        JellyfinSession(
            serverName: serverName,
            baseURL: baseURL,
            userID: userID,
            username: username,
            accessToken: accessToken,
            tokenKey: tokenKey
        )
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
