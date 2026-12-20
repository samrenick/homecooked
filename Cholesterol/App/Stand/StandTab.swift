import SwiftUI

// Stand tab: Nash Stand for the phone, a backup for the iPad. Setlists come from Nash on the Mac
// over Wi-Fi (nash-desktop/ipad.go) exactly as they do on the iPad, and work offline once downloaded.

/// Colors shared with Nash on the Mac.
enum Theme {
    static let green = Color(red: 0x1F / 255, green: 0x4D / 255, blue: 0x3A / 255)
    static let cream = Color(red: 0xF3 / 255, green: 0xF0 / 255, blue: 0xE7 / 255)
    static let lime = Color(red: 0xCC / 255, green: 0xE9 / 255, blue: 0x69 / 255)
    static let stand = Color(white: 0.13)
}

struct StandTab: View {
    @StateObject private var store = Store()
    @StateObject private var finder = MacFinder()
    @State private var playing: SharedSetlist?
    @State private var editingAddress = false

    var body: some View {
        NavigationStack {
            List {
                macSection
                if store.setlists.isEmpty {
                    Section {
                        Text("No setlists on this phone yet. Send one from Nash on your Mac and download it above.")
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 8)
                    }
                }
                if !store.upcoming.isEmpty {
                    Section("Upcoming") { localRows(store.upcoming) }
                }
                if !store.past.isEmpty {
                    Section("Past") { localRows(store.past) }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.cream.ignoresSafeArea())
            .navigationTitle("Stand")
            .refreshable { await finder.refresh() }
        }
        .tint(Theme.green)
        .environmentObject(store)
        .fullScreenCover(item: $playing) { PhoneStandView(setlist: $0).environmentObject(store) }
        .sheet(isPresented: $editingAddress) { AddressSheet(address: $finder.manualAddress) }
        .alert("Download failed", isPresented: Binding(get: { finder.error != nil }, set: { if !$0 { finder.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(finder.error ?? "")
        }
        .onAppear {
            finder.start()
            #if DEBUG
            // Screenshot hook: `-playSaved` opens the first saved setlist without the Mac.
            if ProcessInfo.processInfo.arguments.contains("-playSaved") { playing = store.setlists.first }
            #endif
        }
        #if DEBUG
        // Screenshot hook: `-autoplay N` downloads and opens the Nth shared setlist.
        .onChange(of: finder.shared) { _, shared in
            let args = ProcessInfo.processInfo.arguments
            guard playing == nil, let flag = args.firstIndex(of: "-autoplay"), args.indices.contains(flag + 1),
                  let n = Int(args[flag + 1]), shared.indices.contains(n) else { return }
            Task {
                if store.local(shared[n].id) == nil { await finder.download(shared[n], into: store) }
                try? await Task.sleep(nanoseconds: 500_000_000)
                playing = store.local(shared[n].id)
            }
        }
        #endif
        .onDisappear { finder.stop() }
    }

    @ViewBuilder private var macSection: some View {
        Section {
            if !finder.connected {
                HStack(spacing: 14) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 3) {
                        Text(finder.macName.map { "Connecting to \($0)…" } ?? "Looking for Nash on your Mac…")
                        Text("Open Nash on the Mac. Both need to be on the same Wi-Fi.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
            } else if finder.shared.isEmpty {
                Text("Connected. In Nash on the Mac, open a setlist and click **Send to iPad**.")
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            }
            ForEach(finder.shared) { setlist in
                HStack {
                    SetlistLabel(setlist: setlist)
                    Spacer()
                    downloadButton(setlist)
                }
            }
        } header: {
            Text("From your Mac")
        } footer: {
            HStack(spacing: 4) {
                if finder.connected, let name = finder.macName { Text("Connected to \(name).") }
                Button(finder.manualAddress.isEmpty ? "Can’t find your Mac?" : "Change address") { editingAddress = true }
            }
            .font(.footnote)
        }
    }

    @ViewBuilder private func downloadButton(_ setlist: SharedSetlist) -> some View {
        let local = store.local(setlist.id)
        if finder.downloading.contains(setlist.id) {
            ProgressView().frame(width: 90)
        } else if local?.sharedAt == setlist.sharedAt {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Theme.green)
                .font(.title3)
                .accessibilityLabel("On this phone")
        } else {
            Button {
                Task { await finder.download(setlist, into: store) }
            } label: {
                Text(local == nil ? "Get" : "Update").font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.green)
        }
    }

    private func localRows(_ setlists: [SharedSetlist]) -> some View {
        ForEach(setlists) { setlist in
            Button { playing = setlist } label: {
                HStack {
                    SetlistLabel(setlist: setlist)
                    Spacer()
                    Image(systemName: "play.fill").foregroundStyle(Theme.green)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .swipeActions {
                Button("Remove", role: .destructive) { store.delete(setlist) }
            }
        }
    }
}

private struct SetlistLabel: View {
    let setlist: SharedSetlist

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note.list")
                .font(.title3)
                .foregroundStyle(Theme.green)
                .frame(width: 38, height: 38)
                .background(Theme.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(setlist.formattedDate).font(.headline)
                Text("\(setlist.title) · \(setlist.songSummary)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct AddressSheet: View {
    @Binding var address: String
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("192.168.1.20:8417", text: $draft)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text("Nash on the Mac shows this address at the bottom of each setlist. Leave it empty to find the Mac automatically.")
                }
            }
            .navigationTitle("Mac address")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Connect") { address = draft; dismiss() }
                }
            }
        }
        .onAppear { draft = address }
    }
}
