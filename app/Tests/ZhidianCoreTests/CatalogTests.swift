import Foundation
import Testing
@testable import ZhidianCore

@Suite struct CatalogTests {
    @Test func onlyExactModelMayBeSaved() {
        let data = Data(#"{"data":[{"id":"vision-pro"}]}"#.utf8)
        #expect(KeyCheck.catalogResult(status: 200, data: data, model: "vision-pro") == .available)
        #expect(KeyCheck.catalogResult(status: 200, data: data, model: "vision") == .missingModel)
        for code in [401, 403] {
            #expect(KeyCheck.catalogResult(status: code, data: data, model: "vision-pro") == .denied)
        }
        for code in [302, 402, 404, 429, 500] {
            #expect(KeyCheck.catalogResult(status: code, data: data, model: "vision-pro") == .unavailable)
        }
        for text in ["not json", "{}", #"{"error":"invalid","data":[{"id":"vision-pro"}]}"#] {
            #expect(KeyCheck.catalogResult(status: 200, data: Data(text.utf8), model: "vision-pro") == .unavailable)
        }
    }

    @Test func catalogRoutesAndDisclosure() throws {
        let providers = BrainLaunch.providers.filter(KeyCheck.requiresCatalog)
        #expect(providers.count == 7)
        for p in providers {
            let account = try #require(p.keyAccount)
            let req = try #require(KeyCheck.request(provider: p.name, key: "sample"))
            #expect(req.url?.absoluteString == (KeyCheck.visionBases[p.vendor] ?? "") + "/models")
            #expect(req.httpMethod == "GET" && req.httpBody == nil)
            #expect(!KeyCheck.selectable(p, hasKey: { _ in false }))
            #expect(KeyCheck.selectable(p, hasKey: { $0 == account }))
            #expect(BrainLaunch.spec(provider: p.name, model: "") == "\(p.vendor):\(p.defaultModel)")
            #expect(Disclosure.company(vendor: p.vendor) != nil)
            let keys = BrainLaunch.brainKeyAccounts(provider: p.name, liveProvider: "")
            #expect(keys == [account, "OPENAI_API_KEY"])
        }
    }
}
