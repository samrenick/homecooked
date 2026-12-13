import SwiftUI
import UIKit
import WebKit

// Games tab: WebAssembly builds of the desktop games (built by ~/projects/iosbuild/build-web.sh).
// Nothing is bundled. The games are downloaded from the Mac over Wi-Fi (iosbuild/serve.sh), so new
// games and game updates arrive with "Update from Mac", without reinstalling the app.

struct GameEntry: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let tagline: String
    let files: [String: String]   // file name -> content hash
}

struct GameManifest: Codable {
    var games: [GameEntry]
}

@MainActor
final class GameLibrary: ObservableObject {
    static let shared = GameLibrary()
    static let defaultServer = "http://Samuels-MacBook-Air.local:8765"

    @Published private(set) var games: [GameEntry] = []
    @Published private(set) var status = ""
    @Published private(set) var updating = false
    @AppStorage("gamesServer") var server = GameLibrary.defaultServer

    let root: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Games", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
    private var manifestURL: URL { root.appendingPathComponent("manifest.json") }

    init() {
        if let data = try? Data(contentsOf: manifestURL),
           let m = try? JSONDecoder().decode(GameManifest.self, from: data) {
            games = m.games
        }
    }

    func icon(for game: GameEntry) -> UIImage? {
        UIImage(contentsOfFile: root.appendingPathComponent(game.id).appendingPathComponent("icon.png").path)
    }

    /// Fetches the Mac's manifest and downloads only the files whose hash changed.
    func update() async {
        guard !updating else { return }
        updating = true
        defer { updating = false }
        let base = server.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let manifestRemote = URL(string: base + "/manifest.json") else { status = "That address doesn't look right."; return }
        status = "Contacting the Mac…"
        do {
            var req = URLRequest(url: manifestRemote, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
            req.httpMethod = "GET"
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { status = "The Mac answered, but has no games list."; return }
            let remote = try JSONDecoder().decode(GameManifest.self, from: data)
            let old = Dictionary(uniqueKeysWithValues: games.map { ($0.id, $0) })
            let fm = FileManager.default
            var changed = 0
            for game in remote.games {
                let dir = root.appendingPathComponent(game.id, isDirectory: true)
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                for (file, hash) in game.files.sorted(by: { $0.key < $1.key }) {
                    let dest = dir.appendingPathComponent(file)
                    if old[game.id]?.files[file] == hash, fm.fileExists(atPath: dest.path) { continue }
                    status = "Downloading \(game.name): \(file)…"
                    guard let src = URL(string: "\(base)/\(game.id)/\(file)") else { continue }
                    let (tmp, r) = try await URLSession.shared.download(for: URLRequest(url: src, cachePolicy: .reloadIgnoringLocalCacheData))
                    guard (r as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                    if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
                    try fm.moveItem(at: tmp, to: dest)
                    changed += 1
                }
            }
            // Games the Mac no longer offers are removed.
            for g in games where !remote.games.contains(where: { $0.id == g.id }) {
                try? fm.removeItem(at: root.appendingPathComponent(g.id))
            }
            try JSONEncoder().encode(remote).write(to: manifestURL)
            games = remote.games
            status = changed == 0 ? "Already up to date." : "Updated \(changed) file\(changed == 1 ? "" : "s")."
        } catch {
            status = "Couldn't reach the Mac. Is serve.sh running, and are you on home Wi-Fi?"
        }
    }
}

struct GamesView: View {
    @ObservedObject private var library = GameLibrary.shared
    @State private var playing: GameEntry?
    @State private var editingServer = false

    var body: some View {
        NavigationStack {
            List {
                if library.games.isEmpty {
                    Section {
                        Text("No games yet. Start `iosbuild/serve.sh` on the Mac, then tap Update from Mac.")
                            .foregroundStyle(.secondary)
                    }
                }
                Section {
                    ForEach(library.games) { game in
                        Button { playing = game } label: {
                            HStack(spacing: 14) {
                                Group {
                                    if let img = library.icon(for: game) { Image(uiImage: img).resizable() } else { Color.gray.opacity(0.3) }
                                }
                                .frame(width: 56, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(game.name).font(.headline).foregroundStyle(Color.primary)
                                    Text(game.tagline).font(.subheadline).foregroundStyle(Color.secondary)
                                }
                                Spacer()
                                Image(systemName: "play.fill").foregroundStyle(.tint)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
                Section {
                    Button {
                        Task { await library.update() }
                    } label: {
                        HStack {
                            Label("Update from Mac", systemImage: "arrow.down.circle")
                            Spacer()
                            if library.updating { ProgressView() }
                        }
                    }
                    .disabled(library.updating)
                    if !library.status.isEmpty {
                        Text(library.status).font(.footnote).foregroundStyle(.secondary)
                    }
                } footer: {
                    Button("Mac address: \(library.server)") { editingServer = true }
                        .font(.footnote)
                }
            }
            .navigationTitle("Games")
        }
        .alert("Mac address", isPresented: $editingServer) {
            TextField(GameLibrary.defaultServer, text: $library.server)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            Button("Reset") { library.server = GameLibrary.defaultServer }
            Button("Done", role: .cancel) {}
        } message: {
            Text("Where serve.sh is running, for example \(GameLibrary.defaultServer)")
        }
        .task {
            // Test hooks: `-gamesUpdate YES` updates on launch, `-playGame <id>` then opens that game.
            let d = UserDefaults.standard
            if d.bool(forKey: "gamesUpdate") { await library.update() }
            if let id = d.string(forKey: "playGame") { playing = library.games.first { $0.id == id } }
        }
        .fullScreenCover(item: $playing) { game in
            GamePlayView(game: game, root: library.root) { playing = nil }
        }
    }
}

// MARK: - Playing

/// The rest of Homecooked is portrait-only; games turn the app sideways while they're open.
final class OrientationLock: NSObject, UIApplicationDelegate {
    static var mask: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        Self.mask
    }

    static func set(_ mask: UIInterfaceOrientationMask) {
        Self.mask = mask
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.windows.first?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
        }
    }
}

struct GamePlayView: View {
    let game: GameEntry
    let root: URL
    let close: () -> Void

    var body: some View {
        GameWebView(game: game, root: root, onExit: close)
            .ignoresSafeArea()
            .background(Color.black)
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
            .onAppear { OrientationLock.set(.landscape) }
            .onDisappear { OrientationLock.set(.portrait) }
    }
}

struct GameWebView: UIViewRepresentable {
    let game: GameEntry
    let root: URL
    let onExit: () -> Void

    final class Coordinator: NSObject, WKScriptMessageHandler {
        var onExit: () -> Void
        init(onExit: @escaping () -> Void) { self.onExit = onExit }
        func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.body as? String == "exit" { onExit() }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onExit: onExit) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.setURLSchemeHandler(GameFileHandler(root: root), forURLScheme: GameFileHandler.scheme)
        cfg.userContentController.add(context.coordinator, name: "shelf")   // the page's Exit button
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.allowsInlineMediaPlayback = true
        cfg.websiteDataStore = .default()   // IndexedDB holds the games' saves
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.isOpaque = false
        wv.backgroundColor = .black
        wv.scrollView.isScrollEnabled = false
        wv.scrollView.bounces = false
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        #if DEBUG
        wv.isInspectable = true
        #endif
        wv.load(URLRequest(url: URL(string: "\(GameFileHandler.scheme)://games/\(game.id)/index.html")!))
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "shelf")
        uiView.loadHTMLString("", baseURL: nil)   // stops the game loop and its sound
    }
}

/// Serves the downloaded game files as homecooked-games://games/<id>/<file>.
final class GameFileHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "homecooked-games"
    let root: URL
    init(root: URL) { self.root = root.standardizedFileURL }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let file = root.appendingPathComponent(url.path).standardizedFileURL
        guard file.path.hasPrefix(root.path), let data = try? Data(contentsOf: file, options: .mappedIfSafe) else {
            task.didReceive(HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: nil)!)
            task.didFinish()
            return
        }
        let types = ["html": "text/html", "js": "text/javascript", "wasm": "application/wasm", "png": "image/png"]
        let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                   headerFields: ["Content-Type": types[file.pathExtension] ?? "application/octet-stream",
                                                  "Content-Length": "\(data.count)"])!
        task.didReceive(resp)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}
