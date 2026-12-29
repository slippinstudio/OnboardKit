import SwiftUI

@main
struct OnboardKitPlaygroundApp: App {
    var body: some Scene {
        WindowGroup("OnboardKit Playground") {
            PlaygroundContentView()
                .frame(minWidth: 960, minHeight: 680)
        }
        .defaultSize(width: 1120, height: 760)
    }
}
