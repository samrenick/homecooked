import Foundation

/// Safari asks for the rules when the app reloads the blocker.
final class ContentBlockerRequestHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        do {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("rules.json")
            try SearchTerms.rules(for: SearchTerms.load()).write(to: file, options: .atomic)
            let item = NSExtensionItem()
            item.attachments = [NSItemProvider(contentsOf: file)!]
            context.completeRequest(returningItems: [item])
        } catch {
            context.cancelRequest(withError: error)   // Safari keeps the rules it had
        }
    }
}
