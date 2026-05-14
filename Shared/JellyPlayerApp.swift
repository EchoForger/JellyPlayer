//
//  JellyPlayerApp.swift
//  Shared
//
//  Created by Haonan Wu on 2026/5/14.
//

import SwiftUI

@main
struct JellyPlayerApp: App {
    @StateObject private var appModel = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView(appModel: appModel)
        }
    }
}
