import SwiftUI

@main
struct H5App: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            BrowserScreen()
                .preferredColorScheme(.dark)
        }
    }
}
