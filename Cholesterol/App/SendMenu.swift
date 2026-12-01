import MessageUI
import SwiftUI

/// Someone you message on Teams. The work email is what Teams needs to open the chat.
struct TeamsContact: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var email: String
}

/// Teams contacts saved in UserDefaults as JSON.
@MainActor
final class TeamsContacts: ObservableObject {
    @Published var all: [TeamsContact] = [] { didSet { save() } }
    private let key = "teamsContacts"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([TeamsContact].self, from: data) {
            all = decoded
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(all) { UserDefaults.standard.set(data, forKey: key) }
    }
}

enum TeamsLink {
    /// Opens a Teams chat with `email`, with `message` typed in the compose box.
    /// Tries the Teams app first, then the web link (which also hands off to the app when installed).
    static func open(to email: String, message: String, completion: @escaping (Bool) -> Void) {
        // Encode strictly: Teams reads `+` as a space and `&` would end the parameter early.
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        func enc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: safe) ?? "" }
        let path = "/l/chat/0/0"
        let query = "users=\(enc(email))&message=\(enc(message))"
        let app = URL(string: "msteams://teams.microsoft.com\(path)?\(query)")
        let web = URL(string: "https://teams.microsoft.com\(path)?\(query)")
        guard let app, let web else { return completion(false) }
        UIApplication.shared.open(app) { ok in
            if ok { completion(true) } else { UIApplication.shared.open(web, completionHandler: completion) }
        }
    }
}

/// The paper-plane button on the Dictate screen.
struct SendMenu: View {
    let text: String
    /// Called after the text has gone somewhere, so the screen can clear it (with Undo).
    let didSend: () -> Void

    @StateObject private var contacts = TeamsContacts()
    @State private var composingMessage = false
    @State private var editingContacts = false
    @State private var failure: String?

    var body: some View {
        Menu {
            Button {
                if MFMessageComposeViewController.canSendText() { composingMessage = true }
                else { failure = "This device can't send messages." }
            } label: { Label("Messages", systemImage: "message") }

            Section("Teams") {
                ForEach(contacts.all) { c in
                    Button { sendToTeams(c) } label: { Label(c.name, systemImage: "person.crop.circle") }
                }
                Button { editingContacts = true } label: {
                    Label(contacts.all.isEmpty ? "Add Teams contact…" : "Edit Teams contacts…",
                          systemImage: "person.badge.plus")
                }
            }
        } label: {
            Image(systemName: "paperplane")
                .font(.title2)
                .frame(width: 56, height: 56)
        }
        .accessibilityLabel("Send")
        .sheet(isPresented: $composingMessage) {
            MessageComposer(body: text) { sent in
                composingMessage = false
                if sent { didSend() }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $editingContacts) { TeamsContactsView(contacts: contacts) }
        .alert(failure ?? "", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {}
    }

    private func sendToTeams(_ c: TeamsContact) {
        // Also on the clipboard, in case Teams opens the chat without filling in the message.
        UIPasteboard.general.string = text
        TeamsLink.open(to: c.email, message: text) { ok in
            if ok { didSend() } else { failure = "Couldn't open Teams. Is it installed?" }
        }
    }
}

/// The system Messages compose sheet, pre-filled with the text.
struct MessageComposer: UIViewControllerRepresentable {
    let body: String
    let finished: (_ sent: Bool) -> Void

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.body = body
        vc.messageComposeDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: MFMessageComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(finished: finished) }

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let finished: (Bool) -> Void
        init(finished: @escaping (Bool) -> Void) { self.finished = finished }

        func messageComposeViewController(_ controller: MFMessageComposeViewController,
                                          didFinishWith result: MessageComposeResult) {
            finished(result == .sent)
        }
    }
}

struct TeamsContactsView: View {
    @ObservedObject var contacts: TeamsContacts
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var email = ""

    private var canAdd: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && email.contains("@")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    TextField("Work email", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Add") {
                        contacts.all.append(TeamsContact(name: name.trimmingCharacters(in: .whitespaces),
                                                          email: email.trimmingCharacters(in: .whitespaces)))
                        name = ""; email = ""
                    }
                    .disabled(!canAdd)
                } header: { Text("New contact") } footer: {
                    Text("Teams opens a chat with this person and your text already typed. You tap Send in Teams.")
                }
                if !contacts.all.isEmpty {
                    Section("Contacts") {
                        ForEach(contacts.all) { c in
                            VStack(alignment: .leading) {
                                Text(c.name)
                                Text(c.email).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .onDelete { contacts.all.remove(atOffsets: $0) }
                        .onMove { contacts.all.move(fromOffsets: $0, toOffset: $1) }
                    }
                }
            }
            .navigationTitle("Teams contacts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                if !contacts.all.isEmpty { ToolbarItem(placement: .topBarLeading) { EditButton() } }
            }
        }
    }
}
