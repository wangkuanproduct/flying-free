import Foundation
import ZhidianClient
import ZhidianCore
import SwiftUI

extension AppState {
    static let gatewayBaseKey = "flyingFree.gateway.base"

    func gatewayBase(_ gateway: Gateway) -> String? {
        gateway.base(defaults.string(forKey: Self.gatewayBaseKey))
    }

    /// Commit the destination and model only after the matching credential is safe.
    @discardableResult
    func saveGateway(_ gateway: Gateway, address: String, modelID: String, key: String,
                     persist: (String, String) -> Bool = { KeychainStore.save($0, account: $1) }) -> Bool {
        guard let base = gateway.base(address), let id = Gateway.modelID(modelID) else { return false }
        let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty {
            guard gatewayBase(gateway) == base, keyIsSaved(gateway.account) else { return false }
        } else {
            guard !value.contains(where: { $0.isWhitespace || $0.isNewline }),
                  persist(value, gateway.storageAccount(base: base)) else { return false }
            Self.keyPresence.clear()
        }
        if gateway == .custom { defaults.set(base, forKey: Self.gatewayBaseKey) }
        selectProvider(gateway.name, restoring: id)
        applyBrainSettings()
        return true
    }
}

struct GatewayForm: View {
    @ObservedObject var state: AppState
    let gateway: Gateway
    var saved: () -> Void = {}
    @ViewState private var address = ""
    @ViewState private var model = ""
    @ViewState private var key = ""
    @ViewState private var failed = false

    private var base: String? { gateway.base(address) }
    private var canReuse: Bool {
        base != nil && base == state.gatewayBase(gateway) && state.keyIsSaved(gateway.account)
    }
    private var current: Bool {
        canReuse && state.provider == gateway.name && state.model == Gateway.modelID(model) && key.isEmpty
    }
    private var valid: Bool {
        let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
        return base != nil && Gateway.modelID(model) != nil &&
            (value.isEmpty ? canReuse : !value.contains(where: { $0.isWhitespace || $0.isNewline }))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 9) {
                GridRow {
                    Text("接口地址")
                    if gateway == .ant {
                        Text(Gateway.antBase).textSelection(.enabled)
                    } else {
                        TextField("接口地址", text: $address, prompt: Text("https://example.com/v1"))
                            .onChange(of: address) { _, _ in key = ""; failed = false }
                    }
                }
                GridRow {
                    Text("模型 ID")
                    TextField("模型 ID", text: $model, prompt: Text("填写平台提供的完整模型 ID"))
                }
                GridRow {
                    Text("API 密钥")
                    SecureField("API 密钥", text: $key, prompt: Text(canReuse ? "已存入钥匙串，留空沿用" : "粘贴该平台的 API Key"))
                }
            }
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            if base == nil && !address.isEmpty {
                Text("请输入 HTTPS 地址，去掉账号、密码、查询参数和片段。").foregroundStyle(P.cutawayInk)
            }
            Text("请选择支持图片输入和流式响应的模型，使用 OpenAI 兼容的 Chat Completions 接口。")
                .foregroundStyle(P.ink2).fixedSize(horizontal: false, vertical: true)
            if let base {
                Text("使用时，指令和授权的画面将发往 " + gateway.recipient(base: base) + "，平台可能转发并收费。")
                    .foregroundStyle(P.ink2).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button(current ? "使用中" : "保存并使用") {
                    failed = !state.saveGateway(gateway, address: address, modelID: model, key: key)
                    if !failed { key = ""; saved() }
                }
                .disabled(!valid || current)
                Text(failed ? "未能保存，请检查钥匙串及密钥。" : "仅保存配置，未验证模型可用性。")
                    .foregroundStyle(failed ? P.cutawayInk : P.ink2)
            }
        }
        .font(T.callout)
        .onAppear {
            address = state.gatewayBase(gateway) ?? ""
            model = state.modelForProvider(gateway.name)
        }
    }
}
