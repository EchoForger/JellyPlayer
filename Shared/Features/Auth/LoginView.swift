//
//  LoginView.swift
//  Shared
//

import SwiftUI

struct LoginView: View {
    @ObservedObject var appModel: AppModel
    @State private var serverURL: String
    @State private var username: String
    @State private var password: String

    init(appModel: AppModel) {
        self.appModel = appModel
        let preferredDraft = appModel.preferredLoginDraft
        _serverURL = State(initialValue: preferredDraft?.serverURL.isEmpty == false ? preferredDraft?.serverURL ?? "" : LoginDefaults.serverURL)
        _username = State(initialValue: preferredDraft?.username.isEmpty == false ? preferredDraft?.username ?? "" : LoginDefaults.username)
        _password = State(initialValue: LoginDefaults.password)
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("JellyPlayer")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                        Text("连接你的 Jellyfin 服务器，浏览媒体库并直接播放影片。")
                            .foregroundColor(.secondary)
                    }

                    VStack(spacing: 16) {
                        FormField(title: "服务器") {
                            TextField("https://demo.example.com", text: $serverURL)
                                .platformDisableAutocorrection()
                        }

                        FormField(title: "用户名") {
                            TextField("请输入用户名", text: $username)
                                .platformDisableAutocorrection()
                        }

                        FormField(title: "密码") {
                            SecureField("请输入密码", text: $password)
                        }
                    }
                    .padding(20)
                    .background(Color.secondary.opacity(0.08))
                    .cornerRadius(20)

                    Button(action: login) {
                        HStack {
                            if appModel.isAuthenticating {
                                ActivityIndicatorView(tint: .white)
                            }
                            Text(appModel.isAuthenticating ? "登录中…" : "连接并登录")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(appModel.isAuthenticating || serverURL.isEmpty || username.isEmpty || password.isEmpty)

                    VStack(alignment: .leading, spacing: 8) {
                        TipRow(icon: "network", text: "自动规范化服务器地址并探测 https / http")
                        TipRow(icon: "key.fill", text: "保存登录态，下次打开自动恢复")
                        TipRow(icon: "person.crop.circle.badge.clock", text: "记住最近一次成功登录的服务器与用户名")
                        TipRow(icon: "play.rectangle.fill", text: "首页包含继续观看、接下来观看、最近电影、最近剧集和媒体库入口")
                    }
                    .font(.footnote)
                    .foregroundColor(.secondary)
                }
                .padding(24)
                .frame(maxWidth: 760)
            }
            .platformNavigationTitle("登录")
        }
    }

    private func login() {
        appModel.login(serverURL: serverURL, username: username, password: password)
    }
}

private enum LoginDefaults {
#if DEBUG
    static let serverURL = "localhost:8096"
    static let username = "EchoForger"
    static let password = "whn20010810"
#else
    static let serverURL = ""
    static let username = ""
    static let password = ""
#endif
}
