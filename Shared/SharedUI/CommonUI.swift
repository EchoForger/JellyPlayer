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

#if os(macOS)
final class PlayerWindowCoordinator {
    static let shared = PlayerWindowCoordinator()

    private var window: NSWindow?

    func presentPlayer(api: JellyfinAPI, item: MediaItem) {
        let hostingView = NSHostingView(rootView: PlayerWindowRootView(api: api, item: item))

        let targetWindow: NSWindow
        if let existingWindow = self.window {
            targetWindow = existingWindow
        } else {
            let createdWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1280, height: 760),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            createdWindow.isReleasedWhenClosed = false
            createdWindow.isRestorable = false
            createdWindow.collectionBehavior = [.fullScreenPrimary, .moveToActiveSpace]
            createdWindow.backgroundColor = .black
            createdWindow.minSize = NSSize(width: 960, height: 540)
            createdWindow.center()
            self.window = createdWindow
            targetWindow = createdWindow
        }

        targetWindow.title = item.name
        targetWindow.contentView = hostingView
        targetWindow.makeKeyAndOrderFront(nil)
        targetWindow.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }
}

private struct PlayerWindowRootView: View {
    let api: JellyfinAPI
    let item: MediaItem

    var body: some View {
        PlayerView(api: api, item: item, allowsInlineDismiss: false)
    }
}
#endif

struct ActivityIndicatorView: View {
    var tint: Color = .accentColor

    var body: some View {
#if os(iOS)
        if #available(iOS 14.0, *) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: tint))
        } else {
            LegacyActivityIndicator()
        }
#else
        LegacyActivityIndicator()
#endif
    }
}

struct LoadingMessageView: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            ActivityIndicatorView()
            Text(message)
                .foregroundColor(.secondary)
        }
    }
}

struct PlatformScrollableContainer<Content: View>: View {
    let axes: Axis.Set
    let showsIndicators: Bool
    let content: Content

    init(
        _ axes: Axis.Set = .vertical,
        showsIndicators: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.axes = axes
        self.showsIndicators = showsIndicators
        self.content = content()
    }

    var body: some View {
#if os(macOS)
        if axes == .vertical {
            MacScrollContainer(content: content)
        } else {
            ScrollView(axes, showsIndicators: showsIndicators) {
                content
            }
        }
#else
        ScrollView(axes, showsIndicators: showsIndicators) {
            content
        }
#endif
    }
}

struct CompatibilityIcon: View {
    let systemName: String
    let fallbackText: String

    var body: some View {
#if os(iOS)
        Image(systemName: systemName)
#elseif os(macOS)
        if #available(macOS 11.0, *) {
            Image(systemName: systemName)
        } else {
            Text(fallbackText)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
        }
#endif
    }
}

struct IconTextRow: View {
    let text: String
    let systemName: String
    let fallbackText: String

    var body: some View {
        HStack(spacing: 8) {
            CompatibilityIcon(systemName: systemName, fallbackText: fallbackText)
            Text(text)
        }
    }
}

struct SectionTitleText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 22, weight: .bold))
    }
}

struct SubtitleTitleText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 18, weight: .bold))
    }
}

struct LinearProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.2))
                Capsule()
                    .fill(Color.blue)
                    .frame(width: max(6, proxy.size.width * CGFloat(clampedValue)))
            }
        }
        .frame(height: 6)
    }

    private var clampedValue: Double {
        min(max(value, 0), 1)
    }
}

struct PosterGrid<Item: Identifiable, Content: View>: View {
    let items: [Item]
    let content: (Item) -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(0..<rows.count, id: \.self) { rowIndex in
                HStack(alignment: .top, spacing: 16) {
                    ForEach(rows[rowIndex]) { item in
                        content(item)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                    if rows[rowIndex].count == 1 {
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    private var rows: [[Item]] {
        var result: [[Item]] = []
        var index = 0

        while index < items.count {
            let endIndex = min(index + 2, items.count)
            result.append(Array(items[index..<endIndex]))
            index = endIndex
        }

        return result
    }
}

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
            CompatibilityIcon(systemName: icon, fallbackText: "•")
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
            CompatibilityIcon(systemName: icon, fallbackText: "•")
                .font(.system(size: 34, weight: .bold))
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

struct SingleColumnNavigationStyleModifier: ViewModifier {
    func body(content: Content) -> some View {
#if os(iOS)
        return AnyView(content.navigationViewStyle(StackNavigationViewStyle()))
#else
        return AnyView(content)
#endif
    }
}

extension View {
    func singleColumnNavigationStyle() -> some View {
        modifier(SingleColumnNavigationStyleModifier())
    }

    func platformDisableAutocorrection() -> some View {
#if os(iOS)
        return AnyView(self.disableAutocorrection(true))
#else
        return AnyView(self)
#endif
    }

    func platformNavigationTitle(_ title: String) -> some View {
#if os(macOS)
        return AnyView(self)
#else
        return AnyView(self.navigationTitle(title))
#endif
    }

    func playerStatusBarHidden() -> some View {
#if os(iOS)
        return AnyView(self.statusBar(hidden: true))
#else
        return AnyView(self)
#endif
    }
}

struct PlayerPresentationModifier<PresentedContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let presentedContent: () -> PresentedContent

    func body(content: Content) -> some View {
#if os(iOS)
        return AnyView(content.fullScreenCover(isPresented: $isPresented, content: presentedContent))
#else
        return AnyView(content.sheet(isPresented: $isPresented, content: presentedContent))
#endif
    }
}

extension View {
    func playerPresentation<PresentedContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> PresentedContent
    ) -> some View {
        modifier(PlayerPresentationModifier(isPresented: isPresented, presentedContent: content))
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
    @State private var image: PlatformImage?
    @State private var isLoading = false

    var body: some View {
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [Color.secondary.opacity(0.2), Color.secondary.opacity(0.08)]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if let image = image {
                PlatformImageView(image: image)
                    .scaledToFill()
            } else {
                VStack(spacing: 8) {
                    CompatibilityIcon(systemName: "film", fallbackText: "影")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    if isLoading {
                        ActivityIndicatorView()
                    }
                }
            }
        }
        .clipped()
        .onAppear {
            loadImageIfNeeded()
        }
    }

    private func loadImageIfNeeded() {
        guard image == nil, !isLoading, let url = url else { return }
        isLoading = true

        URLSession.shared.dataTask(with: url) { data, _, _ in
            DispatchQueue.main.async {
                isLoading = false
                guard let data = data else { return }
#if os(iOS)
                image = UIImage(data: data)
#elseif os(macOS)
                image = NSImage(data: data)
#endif
            }
        }.resume()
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

#if os(iOS)
private struct LegacyActivityIndicator: UIViewRepresentable {
    func makeUIView(context: Context) -> UIActivityIndicatorView {
        let indicator = UIActivityIndicatorView(style: .medium)
        indicator.startAnimating()
        return indicator
    }

    func updateUIView(_ uiView: UIActivityIndicatorView, context: Context) {}
}
#elseif os(macOS)
private struct LegacyActivityIndicator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSProgressIndicator {
        let indicator = NSProgressIndicator()
        indicator.style = .spinning
        indicator.controlSize = .regular
        indicator.startAnimation(nil)
        return indicator
    }

    func updateNSView(_ nsView: NSProgressIndicator, context: Context) {}
}

private struct MacScrollContainer<Content: View>: NSViewRepresentable {
    let content: Content

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.verticalScrollElasticity = .allowed
        scrollView.horizontalScrollElasticity = .none

        let hostingView = NSHostingView(rootView: content)
        hostingView.translatesAutoresizingMaskIntoConstraints = false

        let documentView = FlippedDocumentView()
        documentView.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(hostingView)
        scrollView.documentView = documentView

        NSLayoutConstraint.activate([
            hostingView.leadingAnchor.constraint(equalTo: documentView.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: documentView.trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: documentView.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: documentView.bottomAnchor),
            hostingView.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor)
        ])

        context.coordinator.hostingView = hostingView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.hostingView?.rootView = content
        context.coordinator.hostingView?.layoutSubtreeIfNeeded()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var hostingView: NSHostingView<Content>?
    }
}

private final class FlippedDocumentView: NSView {
    override var isFlipped: Bool {
        true
    }
}
#endif
