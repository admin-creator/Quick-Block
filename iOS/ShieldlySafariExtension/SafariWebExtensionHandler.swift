import SafariServices

/// Required entry point for a Safari Web Extension. Blocking is declarative (rules.json), so
/// the extension sends no native messages and receives no browsing data here.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        context.completeRequest(returningItems: [], completionHandler: nil)
    }
}
