//
//  ContentView.swift
//  Shared
//
//  Created by Haonan Wu on 2026/5/14.
//

import SwiftUI

struct ContentView: View {
    @ObservedObject var appModel: AppModel

    var body: some View {
        Group {
            if appModel.isRestoringSession {
                LoadingMessageView(message: "正在恢复会话…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let session = appModel.session {
                MainClientView(appModel: appModel, session: session)
            } else {
                LoginView(appModel: appModel)
            }
        }
        .alert(isPresented: Binding(
            get: { appModel.activeErrorMessage != nil },
            set: { if !$0 { appModel.activeErrorMessage = nil } }
        )) {
            Alert(
                title: Text("请求失败"),
                message: Text(appModel.activeErrorMessage ?? ""),
                dismissButton: .default(Text("知道了"))
            )
        }
    }
}
