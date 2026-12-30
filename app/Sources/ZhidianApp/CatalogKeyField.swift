import Foundation
import ZhidianClient
import ZhidianCore
import SwiftUI

/// Only a positive model-list match can create a saved key for a new vision planner.
/// Changing provider abandons the draft. No screen, task or paid inference is sent.
struct CatalogKeyField: View {
    @ObservedObject var state: AppState
    let provider: BrainLaunch.Provider
    var onVerified: () -> Void = {}
    @ViewState private var draft = KeychainDraft()
    @ViewState private var requestID: UUID?
    @ViewState private var issue: String?

    var body: some View {
        if let account = provider.keyAccount {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(provider.name) · \(provider.defaultModel)").font(T.label)
                    .textSelection(.enabled)
                if state.keyIsSaved(account) && !draft.replacing {
                    HStack {
                        Label(L10n.tr("Saved in Keychain"), systemImage: "checkmark.circle")
                        Spacer()
                        Button(L10n.tr("Replace")) { draft.beginReplacement() }
                    }
                } else {
                    HStack {
                        SecureField(L10n.tr("Paste your @1 key", provider.name), text: $draft.value)
                            .labelsHidden().textFieldStyle(.roundedBorder)
                            .onSubmit { verify(account) }
                        Button(requestID == nil ? L10n.tr("Check and save") : L10n.tr("Checking")) {
                            verify(account)
                        }.disabled(!draft.canSave)
                    }
                    .disabled(requestID != nil)
                    Text(L10n.tr("Key source: @1. Only the model list is checked.", provider.keyHint))
                        .textSelection(.enabled).font(T.callout).foregroundStyle(P.ink2)
                    if let issue { Text(issue).font(T.callout).foregroundStyle(P.cutawayInk) }
                }
            }.onDisappear { requestID = nil }
        }
    }

    private func verify(_ account: String) {
        guard requestID == nil, draft.canSave else { return }
        let key = draft.value
        let base = state.brainBaseURL(vendor: provider.vendor)
        guard case .send(let request, _) = KeyCheck.plan(provider: provider.name, key: key, baseURL: base),
              request.url?.scheme == "https" else {
            issue = L10n.tr("Check the HTTPS service address.")
            return
        }
        let id = UUID()
        requestID = id
        issue = nil
        Task { @MainActor in
            let session = URLSession(configuration: .ephemeral, delegate: NoKeyRedirect(), delegateQueue: nil)
            defer { session.finishTasksAndInvalidate() }
            let reply = try? await session.data(for: request)
            guard requestID == id else { return }
            requestID = nil
            guard draft.value == key, state.brainBaseURL(vendor: provider.vendor) == base else { return }
            guard let (data, response) = reply, let http = response as? HTTPURLResponse else {
                issue = L10n.tr("Could not check the model list. Key not saved.")
                return
            }
            switch KeyCheck.catalogResult(status: http.statusCode, data: data, model: provider.defaultModel) {
            case .available:
                guard draft.save(using: { KeychainStore.save($0, account: account) }) else {
                    issue = L10n.tr("Could not save to Keychain. Try again.")
                    return
                }
                state.keySaved(account: account)
                state.objectWillChange.send()  // refresh the available provider menu too
                onVerified()
            case .denied: issue = L10n.tr("Key or model list access refused. Key not saved.")
            case .missingModel: issue = L10n.tr("This key does not list @1. Key not saved.", provider.defaultModel)
            case .unavailable: issue = L10n.tr("Could not check the model list. Key not saved.")
            }
        }
    }
}

private final class NoKeyRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
