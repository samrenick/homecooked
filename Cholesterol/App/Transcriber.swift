import Foundation
import SwiftUI
import WhisperKit

/// Whisper model choices. Names are folders in huggingface.co/argmaxinc/whisperkit-coreml.
enum WhisperModel: String, CaseIterable, Identifiable {
    case base = "openai_whisper-base.en"
    case small = "openai_whisper-small.en_217MB"
    case large = "openai_whisper-large-v3-v20240930_626MB"

    var id: String { rawValue }
    static let storageKey = "whisperModel"

    var label: String {
        switch self {
        case .base: "Fast"
        case .small: "Balanced"
        case .large: "Most accurate"
        }
    }

    var detail: String {
        switch self {
        case .base: "Whisper base · ~145 MB download"
        case .small: "Whisper small · ~220 MB download"
        case .large: "Whisper large v3 · ~630 MB, slower, any language"
        }
    }

    var englishOnly: Bool { self != .large }
}

/// Records from the mic and transcribes on-device with Whisper. Nothing leaves the phone
/// except the one-time model download.
@MainActor
final class Transcriber: ObservableObject {
    enum Phase: Equatable {
        case idle
        case downloading(Double)
        case loading
        case ready
        case recording
        case transcribing
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var level: Float = 0
    @Published private(set) var elapsed: TimeInterval = 0

    private var whisper: WhisperKit?
    private var loadedModel: WhisperModel?
    private var startedAt: Date?
    private var meterTask: Task<Void, Never>?

    var isBusy: Bool {
        switch phase {
        case .downloading, .loading, .transcribing: true
        default: false
        }
    }

    /// Download (first time only) and load the model.
    func prepare(_ model: WhisperModel) async {
        if loadedModel == model, whisper != nil { return }
        // Both tabs may ask at once; share one download/load.
        if let pending = preparing, preparingModel == model { return await pending.value }
        preparingModel = model
        let task = Task { await load(model) }
        preparing = task
        await task.value
        if preparingModel == model { preparing = nil; preparingModel = nil }
    }

    private static func config(folder: URL) -> WhisperKitConfig {
        WhisperKitConfig(modelFolder: folder.path, verbose: false, logLevel: .error,
                         prewarm: false, load: true, download: false)
    }

    private var preparing: Task<Void, Never>?
    private var preparingModel: WhisperModel?

    /// Where WhisperKit's downloader puts a model: Documents/huggingface/models/<repo>/<variant>.
    /// Documents persists across launches and app updates (it is only lost if the app is deleted).
    private static func localFolder(_ model: WhisperModel) -> URL {
        URL.documentsDirectory
            .appending(path: "huggingface/models/argmaxinc/whisperkit-coreml")
            .appending(path: model.rawValue)
    }

    /// True when every piece of the model is already on the phone.
    private static func isDownloaded(_ model: WhisperModel) -> Bool {
        let folder = localFolder(model)
        return ["MelSpectrogram", "AudioEncoder", "TextDecoder"].allSatisfy {
            FileManager.default.fileExists(atPath: folder.appending(path: "\($0).mlmodelc").path)
        }
    }

    private func load(_ model: WhisperModel) async {
        whisper = nil
        loadedModel = nil
        // Already downloaded: load straight from disk, with no network check at all.
        if Self.isDownloaded(model) {
            phase = .loading
            if let w = try? await WhisperKit(Self.config(folder: Self.localFolder(model))) {
                whisper = w
                loadedModel = model
                phase = .ready
                return
            }
            // Couldn't load from disk: fall through to the normal path, which re-fetches only
            // files that are missing or changed on the server.
        }
        do {
            phase = .downloading(0)
            let folder = try await WhisperKit.download(variant: model.rawValue) { progress in
                Task { @MainActor [weak self] in
                    if case .downloading = self?.phase { self?.phase = .downloading(progress.fractionCompleted) }
                }
            }
            phase = .loading
            whisper = try await WhisperKit(Self.config(folder: folder))
            loadedModel = model
            phase = .ready
        } catch {
            phase = .failed("Couldn't load the speech model. Check your connection and try again.\n\(error.localizedDescription)")
        }
    }

    func start(_ model: WhisperModel) async {
        if whisper == nil || loadedModel != model { await prepare(model) }
        guard let whisper else { return }
        guard await AudioProcessor.requestRecordPermission() else {
            phase = .failed("Microphone access is off. Turn it on in Settings › Privacy › Microphone.")
            return
        }
        do {
            whisper.audioProcessor.purgeAudioSamples(keepingLast: 0)
            try whisper.audioProcessor.startRecordingLive(inputDeviceID: nil, callback: nil)
            phase = .recording
            startedAt = .now
            elapsed = 0
            meterTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(50))
                    guard let self, let w = self.whisper else { return }
                    self.level = w.audioProcessor.relativeEnergy.last ?? 0
                    if let s = self.startedAt { self.elapsed = Date.now.timeIntervalSince(s) }
                }
            }
        } catch {
            phase = .failed("Couldn't start recording: \(error.localizedDescription)")
        }
    }

    /// Stops recording and returns the transcript (empty if nothing was heard).
    func stop() async -> String {
        guard let whisper, phase == .recording else { return "" }
        meterTask?.cancel()
        whisper.audioProcessor.stopRecording()
        level = 0
        let samples = Array(whisper.audioProcessor.audioSamples)
        whisper.audioProcessor.purgeAudioSamples(keepingLast: 0)

        // Under ~0.3s of audio is a mis-tap.
        guard samples.count > Int(WhisperKit.sampleRate) * 3 / 10 else {
            phase = .ready
            return ""
        }
        phase = .transcribing
        let options = DecodingOptions(
            task: .transcribe,
            language: loadedModel?.englishOnly == true ? "en" : nil,
            temperatureFallbackCount: 3,
            usePrefillPrompt: true,
            detectLanguage: loadedModel?.englishOnly == false,
            skipSpecialTokens: true,
            withoutTimestamps: true,
            chunkingStrategy: .vad
        )
        let results = await whisper.transcribe(audioArrays: [samples], decodeOptions: options)
        phase = .ready
        let text = (results.first ?? nil)?.map(\.text).joined(separator: " ") ?? ""
        return Self.clean(text)
    }

    func cancel() {
        meterTask?.cancel()
        whisper?.audioProcessor.stopRecording()
        whisper?.audioProcessor.purgeAudioSamples(keepingLast: 0)
        level = 0
        phase = whisper == nil ? .idle : .ready
    }

    /// Whisper sometimes emits bracketed non-speech tags like "[BLANK_AUDIO]" or "(music)".
    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: #"\[[^\]]*\]|\([^)]*\)"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
