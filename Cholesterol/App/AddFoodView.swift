import SwiftData
import SwiftUI

struct AddFoodView: View {
    /// The day being viewed; food is logged at the current time on that day.
    let day: Date

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var transcriber: Transcriber
    @AppStorage(WhisperModel.storageKey) private var model: WhisperModel = .small
    @Query(sort: \FoodEntry.date, order: .reverse) private var history: [FoodEntry]

    @State private var search = ""
    @State private var category: Food.Category?
    @State private var toast: String?
    @State private var lastAdded: [FoodEntry] = []
    @State private var heard: String?
    @State private var matches: [FoodParser.Match] = []
    @State private var guessing = false

    private var logDate: Date {
        let cal = Calendar.current
        if cal.isDateInToday(day) { return .now }
        // Past day: keep the time of day, move it to that date.
        let t = cal.dateComponents([.hour, .minute], from: .now)
        return cal.date(bySettingHour: t.hour ?? 12, minute: t.minute ?? 0, second: 0, of: day) ?? day
    }

    /// Distinct recent things, including made-up foods.
    private var recents: [FoodEntry] {
        var seen = Set<String>()
        return history.filter { seen.insert($0.name).inserted }.prefix(6).map { $0 }
    }

    private var filtered: [Food] {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        return Food.all.filter { f in
            (category == nil || f.category == category) &&
            (q.isEmpty || f.terms.contains { $0.contains(q) })
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    voiceCard
                    if search.isEmpty && !recents.isEmpty && category == nil {
                        section("Recent") {
                            ForEach(recents) { e in
                                FoodTile(emoji: e.emoji, name: e.name, detail: "\(e.satFat.trimmed) g", level: FatLevel(e.satFat)) {
                                    add(FoodEntry(date: logDate, name: e.name, emoji: e.emoji, satFat: e.satFat,
                                                  cholesterol: e.cholesterol, fiber: e.fiber))
                                }
                            }
                        }
                    }
                    categoryChips
                    section(search.isEmpty ? (category?.rawValue ?? "All foods") : "Matches") {
                        ForEach(filtered) { f in
                            FoodTile(emoji: f.emoji, name: f.name, detail: f.serving, level: FatLevel(f.satFat)) {
                                add(FoodEntry(f, date: logDate))
                            }
                        }
                    }
                    if !search.isEmpty {
                        Button { guessing = true } label: {
                            Label("Add “\(search)” with a quick guess", systemImage: "wand.and.stars")
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .padding()
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search foods")
            .navigationTitle("Add Food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .overlay(alignment: .bottom) { toastView }
            .confirmationDialog("How rich was “\(search)”?", isPresented: $guessing, titleVisibility: .visible) {
                ForEach(Food.Guess.allCases) { g in
                    Button("\(g.label) — \(g.hint)") {
                        add(FoodEntry(date: logDate, name: search.capitalized, emoji: "🍽️", satFat: g.satFat,
                                      cholesterol: g.cholesterol, fiber: g.fiber))
                        search = ""
                    }
                }
            }
            .sheet(item: Binding(get: { heard.map { HeardText(text: $0) } }, set: { if $0 == nil { heard = nil } })) { h in
                VoiceResults(heard: h.text, matches: $matches) {
                    let added = matches.filter { $0.servings > 0 }.map { FoodEntry($0.food, servings: $0.servings, date: logDate) }
                    add(added)
                    heard = nil
                }
            }
            .task { await transcriber.prepare(model) }
        }
    }

    // MARK: Voice

    private var voiceCard: some View {
        let recording = transcriber.phase == .recording
        return Button {
            Task {
                if recording {
                    let text = await transcriber.stop()
                    guard !text.isEmpty else { return }
                    matches = FoodParser.parse(text)
                    heard = text
                } else {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    await transcriber.start(model)
                }
            }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(recording ? Color.red : .accentColor)
                        .frame(width: 48, height: 48)
                        .scaleEffect(recording ? 1 + CGFloat(min(transcriber.level, 1)) * 0.25 : 1)
                        .animation(.easeOut(duration: 0.1), value: transcriber.level)
                    if transcriber.phase == .transcribing {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: recording ? "stop.fill" : "mic.fill")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(voiceTitle).font(.headline)
                    Text(voiceSubtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(12)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(transcriber.isBusy)
    }

    private var voiceTitle: String {
        switch transcriber.phase {
        case .recording: "Listening… tap when done"
        case .transcribing: "Working it out…"
        case .downloading(let p): "Getting voice ready… \(Int(p * 100))%"
        case .loading, .idle: "Getting voice ready…"
        case .failed: "Voice unavailable — tap to retry"
        case .ready: "Say what you ate"
        }
    }

    private var voiceSubtitle: String {
        transcriber.phase == .recording ? "e.g. “two eggs, bacon, and a latte”" : "“A cheeseburger and fries”, “oatmeal with fruit”"
    }

    // MARK: Pieces

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("All", selected: category == nil) { category = nil }
                ForEach(Food.Category.allCases) { c in
                    chip(c.rawValue, selected: category == c) { category = c }
                }
            }
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? Color.accentColor : Color.secondary.opacity(0.15), in: Capsule())
                .foregroundStyle(selected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8, content: content)
        }
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            HStack {
                Text(toast).lineLimit(1)
                Spacer()
                Button("Undo") {
                    for e in lastAdded { context.delete(e) }
                    withAnimation { self.toast = nil }
                }
                .fontWeight(.semibold)
            }
            .padding()
            .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 14))
            .padding()
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func add(_ entry: FoodEntry) { add([entry]) }

    private func add(_ entries: [FoodEntry]) {
        guard !entries.isEmpty else { return }
        entries.forEach(context.insert)
        lastAdded = entries
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        let message = entries.count == 1 ? "Added \(entries[0].emoji) \(entries[0].name)" : "Added \(entries.count) items"
        withAnimation { toast = message }
        Task {
            try? await Task.sleep(for: .seconds(3))
            if toast == message { withAnimation { toast = nil } }
        }
    }
}

private struct HeardText: Identifiable {
    let text: String
    var id: String { text }
}

struct FoodTile: View {
    let emoji: String
    let name: String
    let detail: String
    let level: FatLevel
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(emoji).font(.largeTitle)
                Text(name)
                    .font(.caption.weight(.medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                HStack(spacing: 3) {
                    Circle().fill(level.color).frame(width: 6, height: 6)
                    Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

/// Confirms what was understood from speech before adding.
struct VoiceResults: View {
    let heard: String
    @Binding var matches: [FoodParser.Match]
    let onAdd: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("You said") {
                    Text("“\(heard)”").foregroundStyle(.secondary)
                }
                Section {
                    if matches.isEmpty {
                        Text("Didn't recognize any foods. Try searching instead, or add it with a quick guess.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach($matches) { $m in
                        HStack {
                            Text(m.food.emoji).font(.title2)
                            VStack(alignment: .leading) {
                                Text(m.food.name)
                                Text("\((m.food.satFat * m.servings).trimmed) g sat fat")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Stepper("\(m.servings.trimmed)", value: $m.servings, in: 0...20, step: 0.5)
                                .fixedSize()
                        }
                    }
                    .onDelete { matches.remove(atOffsets: $0) }
                } header: {
                    Text("Found")
                } footer: {
                    if !matches.isEmpty { Text("Adjust amounts or swipe to remove.") }
                }
            }
            .navigationTitle("Add these?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { onAdd() }.disabled(matches.allSatisfy { $0.servings == 0 })
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
