import SwiftUI

struct SetupView: View {
    @State private var input = ""
    @FocusState private var focused: Bool
    var onDone: (String) -> Void

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x101728), Color(hex: 0x1D2B4F)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            VStack(spacing: 22) {
                Spacer()

                Image(systemName: "globe.asia.australia.fill")
                    .font(.system(size: 54))
                    .foregroundColor(.white.opacity(0.9))

                Text("输入网址")
                    .font(.title2.bold())
                    .foregroundColor(.white)

                Text("填一次就记住，以后直接打开")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))

                TextField("https://example.com", text: $input)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .focused($focused)
                    .padding(14)
                    .background(Color.white.opacity(0.1))
                    .cornerRadius(12)
                    .foregroundColor(.white)
                    .onSubmit(submit)

                Button(action: submit) {
                    Text("进入")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                .disabled(WebController.normalize(input) == nil)

                Spacer()
            }
            .padding(28)
        }
        .onAppear { focused = true }
    }

    private func submit() {
        guard let url = WebController.normalize(input) else { return }
        onDone(url.absoluteString)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}
