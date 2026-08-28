import SwiftUI

@main
struct CaptainCloakDemoApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(width: demoWindowSize.width, height: demoWindowSize.height)
        }
        .windowResizability(.contentSize)
    }
}
