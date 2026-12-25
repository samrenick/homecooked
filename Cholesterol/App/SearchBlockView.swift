import SafariServices
import SwiftUI

// Searches tab: words that Safari won't search for, blocked by the SearchBlocker extension.

struct SearchBlockView: View {
    private static let blocker = "com.samuelrenick.cholesterol.searchblocker"

    @State private var terms: [String] = []
    @State private var loaded = false
    @State private var enabled: Bool?
    @State private var entry = ""
    @State private var trial = ""
    @State private var error: String?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Safari blocking", value: enabled.map { $0 ? "On" : "Off" } ?? "…")
                    if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                } footer: {
                    if enabled == false {
                        Text("Turn it on in Settings → Apps → Safari → Extensions → Homecooked Searches.")
                    }
                }

                Section("Try a search") {
                    TextField("What would someone type?", text: $trial)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !trial.trimmingCharacters(in: .whitespaces).isEmpty {
                        if let term = SearchTerms.match(search: trial, in: terms) {
                            Label("Blocked by “\(term)”", systemImage: "nosign").foregroundStyle(.red)
                        } else {
                            Label("Not blocked", systemImage: "checkmark.circle").foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    HStack {
                        TextField("Word or phrase", text: $entry)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit(add)
                        Button("Add", action: add).disabled(SearchTerms.normalize(entry) == nil)
                    }
                    ForEach(terms, id: \.self) { Text($0) }
                        .onDelete { rows in
                            var t = terms
                            t.remove(atOffsets: rows)
                            save(t)
                        }
                } header: {
                    Text("Blocked terms")
                } footer: {
                    Text("Matches whole words. Use * for part of a word: bet* also blocks betting, *bet* also blocks alphabet. Swipe to delete.")
                }
                .disabled(!loaded)
            }
            .navigationTitle("Searches")
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            if !loaded {
                do {
                    terms = try SearchTerms.load()
                    loaded = true
                    await reload()
                } catch {
                    self.error = "Couldn't read the terms: \(error.localizedDescription)"
                }
            }
            await checkEnabled()
        }
    }

    private func add() {
        guard let t = SearchTerms.normalize(entry) else { return }
        if !terms.contains(t) { save([t] + terms) }
        entry = ""
    }

    private func save(_ new: [String]) {
        do {
            try SearchTerms.save(new)
            terms = new
            Task { await reload() }
        } catch {
            self.error = "Couldn't save: \(error.localizedDescription)"
        }
    }

    private func reload() async {
        do {
            try await SFContentBlockerManager.reloadContentBlocker(withIdentifier: Self.blocker)
            error = nil
        } catch {
            self.error = "Safari didn't take the terms: \(error.localizedDescription)"
        }
    }

    private func checkEnabled() async {
        do {
            enabled = try await SFContentBlockerManager.stateOfContentBlocker(withIdentifier: Self.blocker).isEnabled
        } catch {
            self.error = "Couldn't check Safari: \(error.localizedDescription)"
        }
    }
}
