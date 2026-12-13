import SwiftUI

@main
struct HomecookedApp: App {
    @UIApplicationDelegateAdaptor(OrientationLock.self) private var orientation
    @StateObject private var transcriber = Transcriber()
    /// Not persisted: the app always opens on Dictate.
    /// (`-tab N` at launch picks another one, for screenshots.)
    @State private var tab = UserDefaults.standard.integer(forKey: "tab")

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                DictateView()
                    .tabItem { Label("Dictate", systemImage: "mic") }
                    .tag(0)
                ListenView(reply: { tab = 0 })
                    .tabItem { Label("Listen", systemImage: "speaker.wave.2") }
                    .tag(1)
                GamesView()
                    .tabItem { Label("Games", systemImage: "gamecontroller") }
                    .tag(2)
            }
            .environmentObject(transcriber)
        }
    }
}
