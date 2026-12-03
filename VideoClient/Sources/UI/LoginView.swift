import SwiftUI

struct LoginView: View {
    @EnvironmentObject var session: SessionStore
    @State private var showDebug = false

    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                Spacer()

                Image(systemName: "play.rectangle.fill")
                    .font(.system(size: 56))
                    .foregroundColor(.accentColor)

                Text("游客直接进入")
                    .font(.title2.bold())

                Text("服务端只认设备号，不需要注册")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button {
                    Task { await session.guestLogin() }
                } label: {
                    if session.isLoggingIn {
                        ProgressView().frame(maxWidth: .infinity)
                    } else {
                        Text("以游客身份进入").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(session.isLoggingIn)

                if let err = session.errorText {
                    Text(err)
                        .font(.footnote)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Spacer()

                Text("BASE: \(Config.apiBase)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .padding(24)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("调试") { showDebug = true }
                }
            }
            .sheet(isPresented: $showDebug) { DebugView() }
        }
    }
}

struct DebugView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var session: SessionStore
    @ObservedObject private var imgLoader = ImageLoader.shared
    @State private var base = Config.apiBase
    @State private var tokenText = APIClient.shared.token ?? ""

    var body: some View {
        NavigationView {
            Form {
                Section("封面调试") {
                    Text(imgLoader.lastError ?? "无错误")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(imgLoader.lastError == nil ? .secondary : .red)
                    Text("设备号: \(Config.deviceID)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                Section("API BASE") {
                    TextField("https://...", text: $base)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section("手动 Token") {
                    TextField("eyJhbGciOi...", text: $tokenText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(size: 12, design: .monospaced))
                    Button("应用 Token 并进入") {
                        Config.apiBase = base.trimmingCharacters(in: .whitespacesAndNewlines)
                        session.applyToken(tokenText)
                        dismiss()
                    }
                }
                Section("最后一次原始返回") {
                    ScrollView {
                        Text(APIClient.shared.lastRawBody.isEmpty ? "(空)" : APIClient.shared.lastRawBody)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 260)
                }
                Section {
                    Button("只保存 BASE") {
                        Config.apiBase = base.trimmingCharacters(in: .whitespacesAndNewlines)
                        dismiss()
                    }
                }
            }
            .navigationTitle("调试")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
