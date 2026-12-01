import AVFoundation
import SwiftUI

/// Paste a message (from Teams, iMessage, anywhere) and have it read aloud.
struct ListenView: View {
    /// Switches to the Dictate tab to answer.
    var reply: () -> Void

    @StateObject private var speaker = Speaker()
    @AppStorage("listenText") private var text = ""
    @AppStorage("listenRate") private var rate = 0.5

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    Text(text.isEmpty ? "Copy a message, then tap Paste. It will be read out loud right away." : text)
                        .font(.title3)
                        .foregroundStyle(text.isEmpty ? .tertiary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .textSelection(.enabled)
                }
                .frame(maxHeight: .infinity)
                .background(Color(.secondarySystemBackground))
                controls
            }
            .navigationTitle("Listen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { rateMenu }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear", role: .destructive) { speaker.stop(); text = "" }
                        .disabled(text.isEmpty)
                }
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            HStack(spacing: 28) {
                Button(action: reply) {
                    Label("Reply", systemImage: "arrowshape.turn.up.left")
                        .labelStyle(.iconOnly)
                        .font(.title2)
                        .frame(width: 56, height: 56)
                }
                .accessibilityLabel("Reply by voice")

                Button {
                    speaker.isSpeaking ? speaker.stop() : speaker.speak(text, rate: rate)
                } label: {
                    ZStack {
                        Circle().fill(Color.accentColor).frame(width: 76, height: 76)
                        Image(systemName: speaker.isSpeaking ? "stop.fill" : "play.fill")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 96, height: 96)
                }
                .buttonStyle(.plain)
                .disabled(text.isEmpty)
                .opacity(text.isEmpty ? 0.4 : 1)
                .accessibilityLabel(speaker.isSpeaking ? "Stop" : "Read aloud")

                Color.clear.frame(width: 56, height: 56)
            }

            // PasteButton reads the clipboard without iOS's "Allow Paste?" prompt.
            PasteButton(payloadType: String.self) { strings in
                guard let pasted = strings.first?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !pasted.isEmpty else { return }
                Task { @MainActor in
                    text = pasted
                    speaker.speak(pasted, rate: rate)
                }
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private var rateMenu: some View {
        Menu {
            Picker("Speed", selection: $rate) {
                Text("Slow").tag(0.42)
                Text("Normal").tag(0.5)
                Text("Fast").tag(0.56)
                Text("Faster").tag(0.62)
            }
        } label: {
            Image(systemName: "gauge.with.dots.needle.33percent")
        }
    }
}

@MainActor
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var isSpeaking = false
    private let synth = AVSpeechSynthesizer()

    override init() {
        super.init()
        synth.delegate = self
    }

    func speak(_ text: String, rate: Double) {
        synth.stopSpeaking(at: .immediate)
        // Play even with the silent switch on, and duck other audio rather than stopping it.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let u = AVSpeechUtterance(string: text)
        u.rate = Float(rate)
        u.voice = Self.bestVoice
        synth.speak(u)
        isSpeaking = true
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    /// The highest-quality voice installed for the phone's language. Premium/Enhanced voices
    /// can be downloaded in Settings › Accessibility › Spoken Content › Voices.
    private static var bestVoice: AVSpeechSynthesisVoice? {
        let lang = AVSpeechSynthesisVoice.currentLanguageCode()
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == lang }
        return voices.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: lang)
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in self.done() }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        Task { @MainActor in self.done() }
    }

    private func done() {
        guard !synth.isSpeaking else { return }
        isSpeaking = false
        // Hand audio back (and un-duck music) — unless recording has taken over the session.
        let session = AVAudioSession.sharedInstance()
        guard session.category == .playback else { return }
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }
}

#Preview { ListenView(reply: {}) }
