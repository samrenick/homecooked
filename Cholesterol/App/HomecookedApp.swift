import SwiftUI

@main
struct HomecookedApp: App {
    @StateObject private var transcriber = Transcriber()
    /// Not persisted: the app always opens on Dictate.
    @State private var tab = 0

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                DictateView()
                    .tabItem { Label("Dictate", systemImage: "mic") }
                    .tag(0)
                ListenView(reply: { tab = 0 })
                    .tabItem { Label("Listen", systemImage: "speaker.wave.2") }
                    .tag(1)
            }
            .environmentObject(transcriber)
        }
    }
}
