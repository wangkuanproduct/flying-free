import CryptoKit
import Foundation

/// Chat Completions gateways require an explicit model, never an automatic pick.
public enum Gateway: String, Sendable, CaseIterable {
    case ant = "antdigital"
    case custom = "gateway"

    public var name: String { self == .ant ? "蚂蚁数科" : "自定义中转站" }
    public var account: String { rawValue.uppercased() + "_API_KEY" }
    public var baseVariable: String { "FLYINGFREE_" + rawValue.uppercased() + "_BASE_URL" }
    public static let antBase = "https://maas-api.antdigital.com/v1"

    public func base(_ input: String?) -> String? {
        if self == .ant { return Self.antBase }
        guard var value = input?.trimmingCharacters(in: .whitespacesAndNewlines),
              value.hasPrefix("https://"), !value.contains("\\"), !value.contains("%"),
              !value.contains(where: { $0.isWhitespace || $0.isNewline }),
              let url = URLComponents(string: value), let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.port.map({ (1...65535).contains($0) }) ?? true,
              !url.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }),
              KeyCheck.brainAllows(baseURL: value) else { return nil }
        while value.hasSuffix("/") { value.removeLast() }
        let suffix = "/chat/completions"
        if value.hasSuffix(suffix) { value.removeLast(suffix.count) }
        while value.hasSuffix("/") { value.removeLast() }
        return value
    }

    public static func modelID(_ input: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.count <= 256, !value.hasPrefix("-"),
              !value.contains(where: { $0.isWhitespace || $0.isNewline || $0 == "|" }),
              value.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
        return value
    }

    // A different destination must never silently inherit the old credential.
    public func storageAccount(base: String) -> String {
        guard self == .custom else { return account }
        let digest = SHA256.hash(data: Data(base.utf8)).map { String(format: "%02x", $0) }.joined()
        return account + "." + digest
    }

    public func recipient(base: String?) -> String {
        guard let base = self.base(base), let url = URLComponents(string: base), let host = url.host else { return name }
        return name + "（" + host + (url.port.map { ":\($0)" } ?? "") + url.path + "）"
    }
}
