import SwiftUI

/// The stand on a phone: one column of a chart at a time, sized to the screen's width.
/// Swipe or tap the left or right edge to move on; tall columns scroll.
struct PhoneStandView: View {
    /// While a setlist is open, the app never jumps back to Dictate.
    static var isOpen = false
    let setlist: SharedSetlist
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var panels: [PhonePanel] = []
    @State private var index = 0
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
                TabView(selection: $index) {
                    ForEach(Array(panels.enumerated()), id: \.element.id) { position, panel in
                        PanelPage(panel: panel, url: store.chartURL(for: panel.slot, original: showOriginal)) { delta in
                            withAnimation { index = min(max(index + delta, 0), panels.count - 1) }
                        }
                        .tag(position)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .ignoresSafeArea(edges: .bottom)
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

    /// Splits the charts into panels off the main thread, keeping the place in the setlist when switching charts.
    private func load() async {
        let keep = current.map { ($0.slotIndex, $0.page, $0.part) }
        let setlist = setlist
        let urls = setlist.songs.map { store.chartURL(for: $0, original: showOriginal) }
        let built = await Task.detached(priority: .userInitiated) { PhonePanel.panels(for: setlist, urls: urls) }.value
        panels = built
        if let keep {
            index = built.firstIndex { ($0.slotIndex, $0.page, $0.part) == keep }
                ?? built.firstIndex { $0.slotIndex == keep.0 && $0.page == keep.1 }
                ?? built.firstIndex { $0.slotIndex == keep.0 } ?? 0
        }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let flag = args.firstIndex(of: "-panel"), args.indices.contains(flag + 1), let n = Int(args[flag + 1]), built.indices.contains(n) { index = n }
        #endif
    }

    private var current: PhonePanel? { panels.indices.contains(index) ? panels[index] : nil }

    private var nextSong: SharedSlot? {
        guard let current, index == panels.count - 1 || panels[index + 1].slotIndex != current.slotIndex else { return nil }
        return setlist.songs.indices.contains(current.slotIndex + 1) ? setlist.songs[current.slotIndex + 1] : nil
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
                    if let first = panels.firstIndex(where: { $0.slotIndex == songIndex }) { index = first }
                } label: {
                    Text("\(songIndex + 1). \(slot.title)\(slot.hasChart ? "" : " (no chart)")")
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                if let current {
                    Text("\(current.slotIndex + 1). \(current.slot.title)")
                        .font(.headline)
                        .lineLimit(1)
                    Text(subtitle(for: current))
                        .font(.caption)
                        .foregroundStyle(nextSong == nil ? Color.white.opacity(0.6) : Theme.lime)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The road map in a slim row; tap to change it.
    private var sequenceLine: some View {
        let slot = current?.slot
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

    private func subtitle(for panel: PhonePanel) -> String {
        var parts: [String] = []
        if !panel.slot.key.isEmpty, panel.slot.hasChart { parts.append("Key of \(panel.slot.key)") }
        let songPanels = panels.filter { $0.slotIndex == panel.slotIndex }
        if songPanels.count > 1, let at = songPanels.firstIndex(of: panel) { parts.append("\(at + 1)/\(songPanels.count)") }
        if let nextSong { parts.append("Next: \(nextSong.title)") }
        return parts.joined(separator: " · ")
    }
}

/// One panel: its segments stacked at the screen's width, scrolling when taller than the screen.
private struct PanelPage: View {
    let panel: PhonePanel
    let url: URL
    let turn: (Int) -> Void
    @Environment(\.displayScale) private var displayScale
    @State private var images: [UIImage] = []

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width - 12
            let heights = panel.segments.map { $0.height * width / $0.width }
            let total = heights.reduce(0, +)
            // Fit the whole panel on screen when that costs little size; otherwise use the full width and scroll.
            let fit = total > 0 ? min(1, (geometry.size.height - 12) / total) : 1
            let scale = fit > 0.85 ? fit : 1
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    if panel.isPlaceholder {
                        placeholder.frame(width: geometry.size.width, height: geometry.size.height)
                    } else {
                        ForEach(Array(heights.enumerated()), id: \.offset) { i, height in
                            Group {
                                if images.indices.contains(i) {
                                    Image(uiImage: images[i]).resizable().interpolation(.high)
                                } else {
                                    Color.white
                                }
                            }
                            .frame(width: width * scale, height: height * scale)
                        }
                    }
                }
                .background(Color.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .frame(minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .contentShape(Rectangle())
            .onTapGesture { location in
                if location.x < geometry.size.width / 3 { turn(-1) } else if location.x > geometry.size.width * 2 / 3 { turn(1) }
            }
            .task(id: "\(url.path)|\(Int(width))") {
                guard !panel.isPlaceholder, width > 0 else { return }
                let panel = panel, url = url, scale = displayScale
                images = await Task.detached(priority: .userInitiated) {
                    PanelRenderer.render(panel, url: url, width: width, displayScale: scale)
                }.value
            }
        }
    }

    private var placeholder: some View {
        VStack(spacing: 12) {
            Image(systemName: "music.note").font(.system(size: 44)).foregroundStyle(Color.white.opacity(0.4))
            Text(panel.slot.title).font(.title2.bold()).foregroundStyle(.white).multilineTextAlignment(.center)
            Text("No chart yet. Attach one in Nash on the Mac, then resend the setlist.")
                .font(.callout)
                .foregroundStyle(Color.white.opacity(0.6))
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .background(Theme.stand)
    }
}
