//
//  PlaybackDecision.swift
//  Shared
//

import Foundation

struct PlaybackDecision {
    enum Kind: String {
        case directPlay
        case directStream
        case transcode
        case fallbackDirectPlay
        case fallbackHLS
    }

    let url: URL
    let kind: Kind
    let reason: String
    let mediaSourceID: String?
}

struct PlaybackPolicy {
    let session: JellyfinSession
    let deviceID: String

    func decision(for response: PlaybackInfoResponseDTO, fallbackItem: MediaItem) -> PlaybackDecision? {
        guard let source = response.mediaSources?.first else {
            return fallbackDecision(
                for: fallbackItem,
                reason: "PlaybackInfo 没有返回可用媒体源，改用条目兜底地址"
            )
        }

        if let directStreamURL = source.directStreamURL,
           let url = authenticatedPlaybackURL(from: directStreamURL) {
            return PlaybackDecision(
                url: url,
                kind: .directStream,
                reason: "服务器返回了可直接使用的 DirectStreamUrl，优先保留原始清晰度",
                mediaSourceID: source.id ?? fallbackItem.mediaSourceID
            )
        }

        if let path = source.path,
           source.supportsDirectPlay == true,
           isAVPlayerNativeContainer(source.container?.lowercased()),
           let url = authenticatedPlaybackURL(from: path) {
            return PlaybackDecision(
                url: url,
                kind: .directPlay,
                reason: "媒体源支持 AVPlayer 可直接播放的原始容器，优先走 direct play",
                mediaSourceID: source.id ?? fallbackItem.mediaSourceID
            )
        }

        if let transcodingURL = source.transcodingURL,
           let url = authenticatedPlaybackURL(from: transcodingURL) {
            return PlaybackDecision(
                url: url,
                kind: .transcode,
                reason: "原始媒体源不适合当前播放器，回退到服务器转码流",
                mediaSourceID: source.id ?? fallbackItem.mediaSourceID
            )
        }

        return fallbackDecision(
            for: fallbackItem,
            reason: "媒体源没有返回可直接使用的链接，改用条目级兜底播放地址"
        )
    }

    func fallbackDecision(for item: MediaItem, reason: String? = nil) -> PlaybackDecision? {
        let container = item.mediaContainer?.lowercased()
        let mediaSourceID = item.mediaSourceID

        if isAVPlayerNativeContainer(container) {
            guard let url = buildURL(
                path: "Videos/\(item.id)/stream.\(container ?? "mp4")",
                queryItems: [
                    URLQueryItem(name: "static", value: "true"),
                    URLQueryItem(name: "api_key", value: session.accessToken),
                    URLQueryItem(name: "deviceId", value: deviceID),
                    URLQueryItem(name: "mediaSourceId", value: mediaSourceID)
                ]
            ) else {
                return nil
            }

            return PlaybackDecision(
                url: url,
                kind: .fallbackDirectPlay,
                reason: reason ?? "直接使用条目推导出的原始流地址",
                mediaSourceID: mediaSourceID
            )
        }

        guard let url = buildURL(
            path: "Videos/\(item.id)/master.m3u8",
            queryItems: [
                URLQueryItem(name: "api_key", value: session.accessToken),
                URLQueryItem(name: "deviceId", value: deviceID),
                URLQueryItem(name: "mediaSourceId", value: mediaSourceID),
                URLQueryItem(name: "VideoCodec", value: "h264"),
                URLQueryItem(name: "AudioCodec", value: "aac")
            ]
        ) else {
            return nil
        }

        return PlaybackDecision(
            url: url,
            kind: .fallbackHLS,
            reason: reason ?? "直接使用条目推导出的 HLS 兜底地址",
            mediaSourceID: mediaSourceID
        )
    }

    private func buildURL(path: String, queryItems: [URLQueryItem]) -> URL? {
        var components = URLComponents(
            url: session.baseURL.appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = queryItems.filter { item in
            item.value != nil && item.value?.isEmpty == false
        }
        return components?.url
    }

    private func isAVPlayerNativeContainer(_ container: String?) -> Bool {
        guard let container = container else { return false }
        return ["mp4", "m4v", "mov"].contains(container)
    }

    private func authenticatedPlaybackURL(from rawPath: String) -> URL? {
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
}
