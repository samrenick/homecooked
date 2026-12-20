import Foundation

/// Everything lives in Documents/Nash, so it works with no Mac in sight:
///   Setlists/<id>.json        downloaded setlists
///   Charts/<songId>.pdf       charts with Nashville numbers, as rendered on the Mac
///   Charts/<songId>.original.pdf   the same charts as printed, without numbers
///   Sequences/<id>.json       sequences changed on the phone, by slot ID; they outlast updates from the Mac
@MainActor
final class Store: ObservableObject {
    @Published private(set) var setlists: [SharedSetlist] = []
    @Published private var sequenceEdits: [String: [String: String]] = [:]

    private let files = FileManager.default
    private let setlistsDir: URL
    private let chartsDir: URL
    private let sequencesDir: URL

    init(root: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Nash", isDirectory: true)) {
        setlistsDir = root.appendingPathComponent("Setlists", isDirectory: true)
        chartsDir = root.appendingPathComponent("Charts", isDirectory: true)
        sequencesDir = root.appendingPathComponent("Sequences", isDirectory: true)
        for dir in [setlistsDir, chartsDir, sequencesDir] {
            try? files.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        reload()
    }

    var upcoming: [SharedSetlist] { setlists.filter { !$0.isPast } }
    var past: [SharedSetlist] { setlists.filter(\.isPast).reversed() }

    func local(_ id: String) -> SharedSetlist? { setlists.first { $0.id == id } }

    func chartURL(songId: String) -> URL { chartsDir.appendingPathComponent("\(songId).pdf") }

    func originalURL(songId: String) -> URL { chartsDir.appendingPathComponent("\(songId).original.pdf") }

    /// The chart to show for a slot: the original when asked for and available, otherwise the numbered one.
    func chartURL(for slot: SharedSlot, original: Bool) -> URL {
        let url = originalURL(songId: slot.songId)
        return original && files.fileExists(atPath: url.path) ? url : chartURL(songId: slot.songId)
    }

    /// Saves a downloaded setlist. charts and originals map song IDs to freshly downloaded PDFs.
    func save(_ setlist: SharedSetlist, charts: [String: URL], originals: [String: URL] = [:]) throws {
        for (songId, downloaded) in charts {
            try replace(chartURL(songId: songId), with: downloaded)
            // A resend without an original shouldn't leave a stale one behind.
            if originals[songId] == nil { try? files.removeItem(at: originalURL(songId: songId)) }
        }
        for (songId, downloaded) in originals {
            try replace(originalURL(songId: songId), with: downloaded)
        }
        try JSONEncoder().encode(setlist).write(to: manifestURL(setlist.id), options: .atomic)
        reload()
    }

    /// The sequence to play: the phone's edit if there is one, otherwise what the Mac sent.
    func sequence(for slot: SharedSlot, in setlist: SharedSetlist) -> String {
        sequenceEdits[setlist.id]?[slot.id] ?? slot.sequence ?? ""
    }

    func isSequenceEdited(_ slot: SharedSlot, in setlist: SharedSetlist) -> Bool {
        sequenceEdits[setlist.id]?[slot.id] != nil
    }

    /// Saves an edit made on the phone; nil goes back to the Mac's sequence.
    func setSequence(_ sequence: String?, for slot: SharedSlot, in setlist: SharedSetlist) {
        var edits = sequenceEdits[setlist.id] ?? [:]
        edits[slot.id] = sequence == (slot.sequence ?? "") ? nil : sequence
        sequenceEdits[setlist.id] = edits.isEmpty ? nil : edits
        let url = sequencesURL(setlist.id)
        if edits.isEmpty {
            try? files.removeItem(at: url)
        } else {
            try? JSONEncoder().encode(edits).write(to: url, options: .atomic)
        }
    }

    /// Removes a setlist and any charts no other setlist uses. 
    func delete(_ setlist: SharedSetlist) {
        try? files.removeItem(at: manifestURL(setlist.id))
        try? files.removeItem(at: sequencesURL(setlist.id))
        sequenceEdits[setlist.id] = nil
        reload()
        let inUse = Set(setlists.flatMap { $0.songs.map(\.songId) })
        for slot in setlist.songs where slot.hasChart && !inUse.contains(slot.songId) {
            try? files.removeItem(at: chartURL(songId: slot.songId))
            try? files.removeItem(at: originalURL(songId: slot.songId))
        }
    }

    private func replace(_ destination: URL, with downloaded: URL) throws {
        try? files.removeItem(at: destination)
        try files.moveItem(at: downloaded, to: destination)
    }

    private func reload() {
        let urls = (try? files.contentsOfDirectory(at: setlistsDir, includingPropertiesForKeys: nil)) ?? []
        setlists = urls
            .filter { $0.pathExtension == "json" }
            .compactMap { try? JSONDecoder().decode(SharedSetlist.self, from: Data(contentsOf: $0)) }
            .sorted { $0.date < $1.date }
        var edits: [String: [String: String]] = [:]
        for setlist in setlists {
            if let data = try? Data(contentsOf: sequencesURL(setlist.id)), let saved = try? JSONDecoder().decode([String: String].self, from: data) {
                edits[setlist.id] = saved
            }
        }
        sequenceEdits = edits
    }

    private func sequencesURL(_ id: String) -> URL { sequencesDir.appendingPathComponent("\(id).json") }

    private func manifestURL(_ id: String) -> URL { setlistsDir.appendingPathComponent("\(id).json") }

}
