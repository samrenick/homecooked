import SwiftUI

@main
struct HomecookedApp: App {
    @UIApplicationDelegateAdaptor(OrientationLock.self) private var orientation
    @StateObject private var transcriber = Transcriber()
    /// Not persisted: the app always opens on Dictate, and goes back to it after a while away.
    /// (`-tab N` at launch picks another one, for screenshots.)
    @State private var tab = HomecookedApp.launchTab()
    @Environment(\.scenePhase) private var scenePhase
    @State private var backgroundedAt: Date?

    /// Dictate unless a `-tab N` launch argument asks otherwise. Older versions saved the last tab
    /// under the same key, which kept the app opening on Listen, so that saved value is cleared.
    private static func launchTab() -> Int {
        let args = ProcessInfo.processInfo.arguments
        UserDefaults.standard.removeObject(forKey: "tab")
        guard let flag = args.firstIndex(of: "-tab"), args.indices.contains(flag + 1) else { return 0 }
        return Int(args[flag + 1]) ?? 0
    }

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
                StandTab()
                    .tabItem { Label("Stand", systemImage: "music.note.list") }
                    .tag(3)
                SearchBlockView()
                    .tabItem { Label("Searches", systemImage: "magnifyingglass") }
                    .tag(4)
            }
            .environmentObject(transcriber)
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { backgroundedAt = Date() }
                // iOS keeps the app alive in the background, so coming back would otherwise land on the last tab.
                if phase == .active, let away = backgroundedAt, Date().timeIntervalSince(away) > 600, !PhoneStandView.isOpen { tab = 0 }
                if phase == .active { backgroundedAt = nil }
            }
        }
    }
}
