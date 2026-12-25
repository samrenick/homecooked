import SwiftUI

/// The stand on a phone. Each song is one scroll from top to bottom, its columns stacked at the
/// screen's width. Tap to move down through it and on to the next song (tap the left edge to go
/// back). Swiping sideways always changes song.
struct PhoneStandView: View {
    /// While a setlist is open, the app never jumps back to Dictate.
    static var isOpen = false
    let setlist: SharedSetlist
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var panels: [PhonePanel] = []
    @State private var song = 0
    @State private var atEnd = false
    /// Numbers or the chart as printed; remembered between setlists.
    @AppStorage("standShowOriginal") private var showOriginal = false
    @State private var editingSequence: SharedSlot?

    var body: some View {
        VStack(spacing: 0) {
            topBar
            sequenceLine
            if panels.isEmpty {
                Spacer()
                ProgressView().tint(.white)
                Spacer()
            } else {
                TabView(selection: $song) {
                    ForEach(Array(setlist.songs.enumerated()), id: \.element.id) { position, slot in
                        SongPage(panels: panels.filter { $0.slotIndex == position },
                                 url: store.chartURL(for: slot, original: showOriginal),
                                 isCurrent: position == song, atEnd: $atEnd) { go(to: position + $0) }
                            .tag(position)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                bottomBar
            }
        }
        .background(Theme.stand.ignoresSafeArea())
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .task(id: showOriginal) { await load() }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-original") { showOriginal = true }
            #endif
            // A music stand shouldn't dim mid-song.
            UIApplication.shared.isIdleTimerDisabled = true
            Self.isOpen = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            Self.isOpen = false
        }
        .sheet(item: $editingSequence) { slot in
            SequenceEditor(title: slot.title, shared: slot.sequence ?? "", current: store.sequence(for: slot, in: setlist)) {
                store.setSequence($0, for: slot, in: setlist)
            }
        }
    }

    /// Splits the charts into panels off the main thread.
    private func load() async {
        let setlist = setlist
        let urls = setlist.songs.map { store.chartURL(for: $0, original: showOriginal) }
        panels = await Task.detached(priority: .userInitiated) { PhonePanel.panels(for: setlist, urls: urls) }.value
        #if DEBUG
        // Screenshot hook: `-song N` opens the Nth song.
        let args = ProcessInfo.processInfo.arguments
        if let flag = args.firstIndex(of: "-song"), args.indices.contains(flag + 1), let n = Int(args[flag + 1]), setlist.songs.indices.contains(n) { song = n }
        #endif
    }

    private var current: SharedSlot? { slot(at: song) }

    private func slot(at position: Int) -> SharedSlot? {
        setlist.songs.indices.contains(position) ? setlist.songs[position] : nil
    }

    private func go(to position: Int) {
        guard slot(at: position) != nil else { return }
        withAnimation { song = position }
    }

    private var topBar: some View {
        HStack(spacing: 6) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left").font(.system(size: 19, weight: .semibold)).frame(width: 40, height: 44)
            }
            .accessibilityLabel("Setlists")
            songMenu
            Spacer(minLength: 0)
            if setlist.songs.contains(where: { $0.hasOriginal == true }) { chartToggle }
        }
        .padding(.horizontal, 8)
        .frame(height: 52)
        .foregroundStyle(.white)
        .background(Color.black)
    }

    private var songMenu: some View {
        Menu {
            ForEach(Array(setlist.songs.enumerated()), id: \.element.id) { songIndex, slot in
                Button {
                    song = songIndex
                } label: {
                    Text("\(songIndex + 1). \(slot.title)\(slot.hasChart ? "" : " (no chart)")")
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                if let current {
                    HStack(spacing: 5) {
                        Text(current.title).font(.headline).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold)).opacity(0.6)
                    }
                    if current.hasChart, !current.key.isEmpty {
                        Text("Key of \(current.key)").font(.caption).foregroundStyle(Color.white.opacity(0.6))
                    }
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The road map in a slim row; tap to change it.
    private var sequenceLine: some View {
        let slot = current
        let steps = slot.map { SequenceStep.parse(store.sequence(for: $0, in: setlist)) } ?? []
        let edited = slot.map { store.isSequenceEdited($0, in: setlist) } ?? false
        return Button { editingSequence = slot } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.turn.up.right.diamond")
                    .foregroundStyle(Theme.lime.opacity(steps.isEmpty ? 0.35 : 1))
                if steps.isEmpty {
                    Text("No sequence · tap to add").foregroundStyle(Color.white.opacity(0.4))
                } else {
                    Text(steps.map(\.label).joined(separator: " → "))
                        .foregroundStyle(edited ? Theme.lime : .white)
                }
            }
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(Color.black.opacity(0.55))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(slot == nil)
    }

    /// "123" shows the Nashville numbers, "ABC" the chart as printed.
    private var chartToggle: some View {
        HStack(spacing: 0) {
            ForEach([false, true], id: \.self) { original in
                Button { showOriginal = original } label: {
                    Text(original ? "ABC" : "123")
                        .font(.caption.weight(.bold).monospaced())
                        .frame(width: 40, height: 30)
                        .background(showOriginal == original ? Theme.lime : Color.clear, in: Capsule())
                        .foregroundStyle(showOriginal == original ? Theme.green : Color.white)
                }
                .accessibilityLabel(original ? "Original chords" : "Nashville numbers")
            }
        }
        .padding(2)
        .background(Color.white.opacity(0.12), in: Capsule())
    }

    /// Where you are in the set, with the songs on either side. The next one lights up when a tap leads to it.
    private var bottomBar: some View {
        HStack(spacing: 8) {
            songButton(song - 1, forward: false)
            VStack(spacing: 3) {
                Text("\(song + 1) of \(setlist.songs.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.white.opacity(0.6))
                // More of this song below.
                Image(systemName: "chevron.compact.down")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.lime)
                    .opacity(atEnd ? 0 : 1)
                    .accessibilityHidden(true)
            }
            .fixedSize()
            songButton(song + 1, forward: true)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(Color.black.ignoresSafeArea(edges: .bottom))
    }

    private func songButton(_ position: Int, forward: Bool) -> some View {
        Button { go(to: position) } label: {
            HStack(spacing: 6) {
                if let slot = slot(at: position) {
                    if !forward { Image(systemName: "chevron.left") }
                    Text(slot.title).lineLimit(1)
                    if forward { Image(systemName: "chevron.right") }
                } else if forward {
                    Text("Last song").opacity(0.5)
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(forward && atEnd && slot(at: position) != nil ? Theme.lime : Color.white.opacity(0.7))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: forward ? .trailing : .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(slot(at: position) == nil)
        .accessibilityLabel(slot(at: position).map { "\(forward ? "Next" : "Previous") song: \($0.title)" } ?? "Last song")
    }
}

/// One song: every column of its chart in reading order, in a single scroll.
private struct SongPage: View {
    let panels: [PhonePanel]
    let url: URL
    let isCurrent: Bool
    /// Whether the bottom of the current song is on screen.
    @Binding var atEnd: Bool
    /// Moves to the next (1) or previous (-1) song.
    let changeSong: (Int) -> Void
    private static let gap: CGFloat = 10

    @State private var position = ScrollPosition(edge: .top)
    @State private var offset: CGFloat = 0
    /// Where a tap is scrolling to, so quick taps add up instead of starting from mid-scroll.
    @State private var target: CGFloat?

    var body: some View {
        GeometryReader { geometry in
            let view = geometry.size
            let columns = panels.map { columnSizes($0, in: view) }
            let flow = flow(columns, viewHeight: view.height)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: Self.gap) {
                    ForEach(Array(panels.enumerated()), id: \.element.id) { i, panel in
                        if panel.isPlaceholder {
                            placeholder(panel).frame(width: view.width, height: view.height)
                        } else {
                            PanelImage(panel: panel, url: url, sizes: columns[i], renderWidth: view.width - 12)
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: view.height)
            }
            .scrollPosition($position)
            .scrollBounceBehavior(.basedOnSize)
            .onScrollGeometryChange(for: CGFloat.self, of: \.contentOffset.y) { offset = $1 }
            .onScrollPhaseChange { _, phase in if phase == .idle || phase == .interacting { target = nil } }
            .contentShape(Rectangle())
            .onTapGesture { location in
                move(forward: location.x > view.width / 3, flow)
            }
            .onChange(of: [isCurrent, flow.isAtEnd(offset)], initial: true) { _, now in
                if now[0] { atEnd = now[1] }
            }
            #if DEBUG
            // Screenshot hook: `-taps N` taps forward N times, a second apart.
            .task(id: isCurrent) {
                guard isCurrent, UserDefaults.standard.integer(forKey: "taps") > 0 else { return }
                try? await Task.sleep(for: .seconds(1))
                DebugTaps.shared.run(UserDefaults.standard.integer(forKey: "taps"))
            }
            .onReceive(DebugTaps.shared.taps) { if isCurrent { move(forward: true, flow) } }
            #endif
        }
        .task(id: isCurrent) {
            // Coming back to a song starts at its top; reset once it has slid out of sight.
            guard !isCurrent, (try? await Task.sleep(for: .seconds(0.6))) != nil else { return }
            position.scrollTo(edge: .top)
        }
    }

    private func move(forward: Bool, _ flow: SongFlow) {
        let from = target ?? offset
        guard let to = forward ? flow.next(from: from) : flow.previous(from: from) else {
            changeSong(forward ? 1 : -1)
            return
        }
        target = to
        withAnimation(.easeInOut(duration: 0.3)) { position.scrollTo(y: to) }
    }

    /// The column's pieces at the screen's width, or slightly smaller if that fits it on one screen.
    private func columnSizes(_ panel: PhonePanel, in view: CGSize) -> [CGSize] {
        let width = view.width - 12
        guard width > 0 else { return [] }
        let heights = panel.segments.map { $0.height * width / $0.width }
        let fit = min(1, view.height / max(heights.reduce(0, +), 1))
        let scale = fit > 0.85 ? fit : 1
        return heights.map { CGSize(width: width * scale, height: $0 * scale) }
    }

    private func flow(_ columns: [[CGSize]], viewHeight: CGFloat) -> SongFlow {
        var y: CGFloat = 0
        var starts: [CGFloat] = []
        for (panel, sizes) in zip(panels, columns) {
            starts.append(y)
            y += (panel.isPlaceholder ? viewHeight : sizes.reduce(0) { $0 + $1.height }) + Self.gap
        }
        return SongFlow(starts: starts, contentHeight: y - Self.gap, viewHeight: viewHeight)
    }

    private func placeholder(_ panel: PhonePanel) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "music.note").font(.system(size: 44)).foregroundStyle(Color.white.opacity(0.4))
            Text(panel.slot.title).font(.title2.bold()).foregroundStyle(.white).multilineTextAlignment(.center)
            Text("No chart yet. Attach one in Nash on the Mac, then resend the setlist.")
                .font(.callout)
                .foregroundStyle(Color.white.opacity(0.6))
                .multilineTextAlignment(.center)
        }
        .padding(24)
    }
}

/// One column of a chart, its segments stacked.
private struct PanelImage: View {
    let panel: PhonePanel
    let url: URL
    let sizes: [CGSize]
    let renderWidth: CGFloat
    @Environment(\.displayScale) private var displayScale
    @State private var images: [UIImage] = []

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(sizes.enumerated()), id: \.offset) { i, size in
                Group {
                    if images.indices.contains(i) {
                        Image(uiImage: images[i]).resizable().interpolation(.high)
                    } else {
                        Color.white
                    }
                }
                .frame(width: size.width, height: size.height)
            }
        }
        .background(Color.white)
        .task(id: "\(url.path)|\(Int(renderWidth))") {
            guard renderWidth > 0 else { return }
            let panel = panel, url = url, width = renderWidth, scale = displayScale
            images = await Task.detached(priority: .userInitiated) {
                PanelRenderer.render(panel, url: url, width: width, displayScale: scale)
            }.value
        }
    }
}

#if DEBUG
import Combine

@MainActor
private final class DebugTaps {
    static let shared = DebugTaps()
    let taps = PassthroughSubject<Void, Never>()
    private var started = false

    func run(_ count: Int) {
        guard !started else { return }
        started = true
        Task {
            for _ in 0..<count {
                taps.send()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}
#endif
