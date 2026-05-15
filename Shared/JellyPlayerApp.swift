//
//  JellyPlayerApp.swift
//  Shared
//
//  Created by Haonan Wu on 2026/5/14.
//

import SwiftUI

#if os(iOS)
@main
struct JellyPlayerApp: App {
    @StateObject private var appModel = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView(appModel: appModel)
        }
    }
}
#elseif os(macOS)
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private let appModel = AppModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSLog("JellyPlayer macOS did finish launching")
        NSApp.setActivationPolicy(.regular)
        configureMainWindowIfNeeded()
        showMainWindow()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        NSLog("JellyPlayer macOS did become active")
        showMainWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        NSLog("JellyPlayer macOS should handle reopen, visible=%@", flag.description)
        showMainWindow()
        return true
    }

    private func configureMainWindowIfNeeded() {
        guard window == nil else { return }

        NSLog("JellyPlayer macOS configuring main window")

        let contentView = ContentView(appModel: appModel)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1180, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "JellyPlayer"
        window.minSize = NSSize(width: 960, height: 640)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.level = .normal
        window.contentView = NSHostingView(rootView: contentView)
        window.delegate = self
        self.window = window
        NSLog("JellyPlayer macOS main window configured: %@", NSStringFromRect(window.frame))
    }

    private func showMainWindow() {
        configureMainWindowIfNeeded()
        guard let window = window else { return }

        if !window.isVisible {
            window.center()
        }

        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        NSLog(
            "JellyPlayer macOS show window visible=%@ key=%@ main=%@ frame=%@ appWindows=%ld",
            window.isVisible.description,
            window.isKeyWindow.description,
            window.isMainWindow.description,
            NSStringFromRect(window.frame),
            NSApp.windows.count
        )
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

extension AppDelegate: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        NSLog("JellyPlayer macOS window will close")
    }

    func windowDidBecomeKey(_ notification: Notification) {
        NSLog("JellyPlayer macOS window became key")
    }

    func windowDidMiniaturize(_ notification: Notification) {
        NSLog("JellyPlayer macOS window miniaturized")
    }
}

@main
enum JellyPlayerMacMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        _ = NSApplicationMain(CommandLine.argc, CommandLine.unsafeArgv)
    }
}
#endif
