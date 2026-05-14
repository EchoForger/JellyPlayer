//
//  CommonUI.swift
//  Shared
//

import SwiftUI

#if os(iOS)
import UIKit
typealias PlatformImage = UIImage
#elseif os(macOS)
import AppKit
typealias PlatformImage = NSImage
#endif

struct FormField<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
            content
        }
    }
}

struct SettingsRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

struct TipRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
            Text(text)
        }
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 34))
            Text(title)
                .font(.headline)
            Text(message)
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}

struct MetaSection: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            Text(text)
                .foregroundColor(.secondary)
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.white)
            .background(configuration.isPressed ? Color.blue.opacity(0.75) : Color.blue)
            .cornerRadius(14)
    }
}

struct RemoteArtworkView: View {
    let url: URL?
    @StateObject private var loader = ImageLoader()

    var body: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [Color.secondary.opacity(0.2), Color.secondary.opacity(0.08)]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if let image = loader.image {
                PlatformImageView(image: image)
                    .scaledToFill()
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "film")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    if loader.isLoading {
                        ProgressView()
                    }
                }
            }
        }
        .clipped()
        .onAppear {
            loader.load(from: url)
        }
    }
}

struct PlatformImageView: View {
    let image: PlatformImage

    var body: some View {
#if os(iOS)
        Image(uiImage: image)
            .resizable()
#elseif os(macOS)
        Image(nsImage: image)
            .resizable()
#endif
    }
}

final class ImageLoader: ObservableObject {
    @Published var image: PlatformImage?
    @Published var isLoading = false
    private var task: URLSessionDataTask?

    func load(from url: URL?) {
        guard image == nil, !isLoading, let url = url else { return }
        isLoading = true
        task = URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            DispatchQueue.main.async {
                self?.isLoading = false
                guard let data = data else { return }
#if os(iOS)
                self?.image = UIImage(data: data)
#elseif os(macOS)
                self?.image = NSImage(data: data)
#endif
            }
        }
        task?.resume()
    }
}
