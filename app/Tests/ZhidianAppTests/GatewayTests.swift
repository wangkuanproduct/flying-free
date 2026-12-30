import Foundation
import ZhidianCore
import Testing
@testable import ZhidianApp

@MainActor
@Suite struct GatewayTests {
    private func withStore(_ test: (UserDefaults) -> Void) {
        let suite = "ai.flyingfree.gateway-tests." + UUID().uuidString
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        store.set("Demo", forKey: "provider")
        test(store)
    }

    @Test func firstRunIgnoresLegacyCompletionAndResumesOnlyOurOwnProgress() {
        withStore { store in
            #expect(!AppState(store: store).onboarded)
            store.set(true, forKey: "onboarded")
            store.set("voice", forKey: "onboardingStep")
            let state = AppState(store: store)
            #expect(!state.onboarded && state.onboardingResumeStep == nil)
            state.onboardingResumeStep = "permissions"
            let reopened = AppState(store: store)
            #expect(!reopened.onboarded && reopened.onboardingResumeStep == "permissions")
            reopened.onboarded = true
            reopened.onboardingResumeStep = nil
            #expect(AppState(store: store).onboarded)
            #expect(store.bool(forKey: "onboarded"))
            #expect(store.string(forKey: "onboardingStep") == "voice")
        }
    }

    @Test func onlyExplicitValidGateways() {
        for address in ["", "http://example.org", "https://", "https://a:b@example.org", "https://example.org/?key=x",
                        "https://example.org/#x", "https://a b", "https://example.org/../v1", "https://example.org:99999/v1"] {
            #expect(Gateway.custom.base(address) == nil)
        }
        #expect(Gateway.custom.base(" https://example.org/api/v1/chat/completions/ ") == "https://example.org/api/v1")
        #expect(Gateway.ant.base("https://example.org") == "https://maas-api.antdigital.com/v1")
        #expect(Gateway.modelID("   ") == nil)
        #expect(Gateway.modelID("a\nb") == nil)
        #expect(Gateway.modelID(" team/vision:beta ") == "team/vision:beta")
        let automatic = ModelChoice.firstWorking(keySaved: { $0 == Gateway.ant.account || $0 == Gateway.custom.account },
                                                chatgpt: .unchecked, ollamaModels: [])
        #expect(automatic.provider == "Demo")
    }

    @Test func isolatedCommitAndRestore() {
        withStore { store in
            let state = AppState(store: store)
            let first = "https://one.example/v1"
            let second = "https://two.example/v1"
            var applies = 0
            state.applyBrainSettings = { applies += 1 }
            state.keyIsSaved = { _ in false }
            #expect(!state.saveGateway(.custom, address: first, modelID: "test", key: "fake") { _, _ in false })
            #expect(state.provider == "Demo" && state.gatewayBase(.custom) == nil && applies == 0)
            var storage = ""
            let ok = state.saveGateway(.custom, address: first, modelID: "team/vision", key: "fake") { _, account in
                storage = account
                return true
            }
            #expect(ok && applies == 1 && state.providerSpec == "gateway:team/vision")
            #expect(storage != Gateway.custom.storageAccount(base: second))
            #expect(!store.dictionaryRepresentation().values.contains { $0 as? String == "fake" })
            state.keyIsSaved = { $0 == Gateway.custom.account }
            #expect(state.missingKey == nil)
            #expect(!state.saveGateway(.custom, address: second, modelID: "new", key: ""))
            #expect(state.saveGateway(.custom, address: first, modelID: "next", key: ""))
            let reopened = AppState(store: store)
            #expect(reopened.providerSpec == "gateway:next" && reopened.brainBaseURL(vendor: "gateway") == first)
            #expect(reopened.notesRecipient?.contains("one.example") == true)
            #expect(state.saveGateway(.ant, address: "", modelID: "vision", key: "fake") { _, account in
                account == "ANTDIGITAL_API_KEY"
            })
            #expect(state.providerSpec == "antdigital:vision")
            state.chooseModel(Gateway.custom.name)
            #expect(state.providerSpec == "gateway:next")
        }
    }

    @Test func changingGatewayRequiresFreshConsent() {
        func recipients(_ address: String) -> [String] {
            Disclosure.recipients(provider: Gateway.custom.name, model: "team/vision", liveProvider: nil,
                                  openAIKey: false, baseURL: { _ in address })
        }
        let old = recipients("https://one.example/v1")
        let new = recipients("https://two.example/v1")
        var consent = Disclosure.Consent()
        consent.accept(old)
        #expect(consent.covers(old) && !consent.covers(new))
        #expect(old != new && old.first?.contains("one.example") == true)
        #expect(new.first?.contains("two.example") == true)
        #expect(Disclosure.recipient(spec: "gateway:team/vision", baseURL: { _ in "https://two.example/v1" }) == new.first)
    }
}
