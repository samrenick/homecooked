import SwiftUI
import UIKit

struct DictateView: View {
    @EnvironmentObject private var transcriber: Transcriber
    @AppStorage(WhisperModel.storageKey) private var model: WhisperModel = .small
    @AppStorage("autoCopy") private var autoCopy = true
    // Kept across launches so a draft is never lost.
    @AppStorage("dictationDraft") private var text = ""

    @State private var copied = false
    @FocusState private var editing: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                editor
                controls
            }
            .navigationTitle("Dictate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { modelMenu }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear", role: .destructive) { text = "" }
                        .disabled(text.isEmpty || transcriber.phase == .recording)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { editing = false }
                }
            }
            .task { await transcriber.prepare(model) }
            .onChange(of: model) { _, m in Task { await transcriber.prepare(m) } }
        }
    }

    private var editor: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .focused($editing)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 12)
                .padding(.top, 8)
            if text.isEmpty {
                Text("Tap the mic and start talking. Edit the text here, then copy it into Messages, Teams, or anywhere else.")
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 17)
                    .padding(.top, 16)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxHeight: .infinity)
        .background(Color(.secondarySystemBackground))
    }

    private var controls: some View {
        VStack(spacing: 14) {
            status
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(minHeight: 18)

            HStack(alignment: .center) {
                ShareLink(item: text) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .labelStyle(.iconOnly)
                        .font(.title2)
                        .frame(width: 56, height: 56)
                }
                .disabled(text.isEmpty)

                Spacer()
                RecordButton(recording: transcriber.phase == .recording,
                             level: transcriber.level,
                             disabled: transcriber.isBusy,
                             action: toggleRecording)
                Spacer()

                Button(action: copy) {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .font(.title2)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 56, height: 56)
                }
                .disabled(text.isEmpty)
                .accessibilityLabel("Copy")
            }
            .padding(.horizontal, 28)

            Button(action: copy) {
                Text(copied ? "Copied" : "Copy Text")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(text.isEmpty)
            .padding(.horizontal)
        }
        .padding(.vertical, 14)
        .background(.bar)
    }

    @ViewBuilder
    private var status: some View {
        switch transcriber.phase {
        case .idle, .loading:
            Label("Loading speech model…", systemImage: "hourglass")
        case .downloading(let p):
            HStack {
                Text("Downloading \(model.label.lowercased()) model (one time)")
                ProgressView(value: p).frame(width: 80)
            }
        case .ready:
            Text(text.isEmpty ? "On-device Whisper · \(model.label)" : "Tap the mic to add more")
        case .recording:
            Text("Listening… \(Duration.seconds(transcriber.elapsed).formatted(.time(pattern: .minuteSecond)))")
                .monospacedDigit()
                .foregroundStyle(.red)
        case .transcribing:
            HStack(spacing: 6) { ProgressView(); Text("Transcribing…") }
        case .failed(let message):
            HStack {
                Text(message).lineLimit(3).foregroundStyle(.red)
                Button("Retry") { Task { await transcriber.prepare(model) } }
            }
            .padding(.horizontal)
        }
    }

    private var modelMenu: some View {
        Menu {
            Picker("Accuracy", selection: $model) {
                ForEach(WhisperModel.allCases) { m in
                    VStack { Text(m.label); Text(m.detail) }.tag(m)
                }
            }
            Toggle("Copy automatically", isOn: $autoCopy)
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .disabled(transcriber.phase == .recording || transcriber.isBusy)
    }

    private func toggleRecording() {
        editing = false
        Task {
            if transcriber.phase == .recording {
                let heard = await transcriber.stop()
                guard !heard.isEmpty else { return }
                text = text.isEmpty ? heard : text + " " + heard
                if autoCopy { copy() }
            } else {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                await transcriber.start(model)
            }
        }
    }

    private func copy() {
        UIPasteboard.general.string = text
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation { copied = false }
        }
    }
}

struct RecordButton: View {
    let recording: Bool
    let level: Float
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(.red.opacity(0.18))
                    .scaleEffect(recording ? 1 + CGFloat(min(level, 1)) * 0.45 : 1)
                    .animation(.easeOut(duration: 0.1), value: level)
                Circle()
                    .fill(recording ? .red : .accentColor)
                    .frame(width: 76, height: 76)
                Image(systemName: recording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 96, height: 96)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
        .accessibilityLabel(recording ? "Stop recording" : "Start recording")
    }
}

#Preview { DictateView().environmentObject(Transcriber()) }
