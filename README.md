<div align="center">
  <img src="app/Resources/BrandMark.png" width="88" alt="Flying Free 纸飞机图标">
  <h1>Flying Free · 智点</h1>
  <p><strong>用中文描述任务，在 Mac 上查看计划、跟随操作或授权执行。</strong></p>
  <p>macOS 14+　·　SwiftUI　·　Python　·　MIT</p>
  <p><a href="#下载安装">下载 DMG</a>　 · 　<a href="#从源码运行">从源码运行</a>　 · 　<a href="docs/使用说明.md">使用说明</a>　 · 　<a href="#接入自己的模型">接入模型</a></p>
</div>

Flying Free 是一款常驻 macOS 菜单栏的中文 AI 桌面助手，支持文字和语音输入。你可以先看操作计划，或在需要时让助手结合指定窗口的内容给出下一步指引。

<p align="center"><img src="docs/onboarding-gateway.png" width="720" alt="首次引导和自定义中转站配置界面"></p>

## 下载安装

**[下载 Flying Free 测试版 DMG](https://github.com/wangkuanproduct/flying-free/releases/tag/v0.4.0-beta.3)**　适用于 Apple 芯片 Mac，macOS 14 及以上。

在发布页的 Assets 中选择 `.dmg`，打开后将 Flying Free 拖到「应用程序」，弹出镜像后从「应用程序」启动。GitHub 的 Download ZIP 仅包含源码，双击其中的启动脚本前需要先编译。

本版使用临时签名，未使用 Developer ID 签名，未经 Apple 公证。macOS 可能阻止打开，详见 [Apple 安全说明](https://support.apple.com/zh-cn/102445)。新版使用独立标识，请先退出旧版，再按需为 Flying Free 授权和配置密钥。

## 能做什么

| 场景 | 使用方式 |
| --- | --- |
| 第一次体验 | 选择演示模型，在练习界面查看模拟操作，无需 API 密钥 |
| 执行与引导 | 在模拟、后台、接管和引导模式间选择，保留风险操作确认和紧急停止 |
| 控制分享范围 | 选择整个屏幕或单个应用，授权前检查接收方 |
| 回顾任务 | 在历史记录中查看任务、步骤和执行结果 |

## 从源码运行

准备 macOS 14 或更新系统、Swift 6 命令行工具，以及 Python 3.11+ 或 uv。建议使用 Apple 芯片 Mac 和 Python 3.12。首次构建需要联网安装依赖。

```sh
git clone https://github.com/wangkuanproduct/flying-free.git
cd flying-free
make app-adhoc
make open
```

首次进入「选择智能体」，点「先试一下“向下滚动”」查看模拟反馈，或选择演示模型完成引导。演示不会实际操作桌面。已完成引导的用户可以在「设置 → 通用 → 重新运行设置向导」返回。

源码构建使用本机临时签名，重新构建后 macOS 可能要求重新授权。内置更新渠道沿用上游，更新中文版请使用本仓库的发布页。

## 接入自己的模型

打开「设置 → 模型 → 服务商」，也可以在首次引导的「手动设置」中配置。

- **蚂蚁数科**预填[官方接口地址](https://maas.antdigital.com/dt-maas-docs/)，填写已开通的模型 ID 和密钥。
- **自定义中转站**接受 HTTPS 基础地址，需要兼容 OpenAI Chat Completions、Bearer 认证、图片输入与流式响应。
- 其他服务商的配置方式见[使用说明](docs/使用说明.md)。

| 蚂蚁数科 | 自定义中转站 |
| --- | --- |
| ![蚂蚁数科配置](docs/settings-ant.png) | ![自定义中转站配置](docs/settings-gateway.png) |

截图采用演示数据。密钥保存在 macOS 钥匙串。连接外部服务后，任务内容和授权画面可能发给所选服务商及其上游并产生费用。建议先使用无敏感内容的单个窗口。进入接管模式后可连按两次 Esc 停止。

## 本机验证

构建完成后，在项目目录运行以下命令。自测使用独立设置和演示模型，检查引导、共享授权与模拟任务。真实模型、持续语音和具体平台的计费权限需要单独验证。

```sh
.venv/bin/python scripts/check_zh.py
app/build/Freefall.app/Contents/MacOS/Freefall --self-test "$(mktemp -d)"
app/scripts/test.sh --filter 'ZhidianAppTests|BrainLaunchTests|KeyCheckTests|ModelChoiceTests|DisclosureTests|CatalogTests|GatewayTests|OnboardingFlowTests'
```

## 源码与许可

- `app/Sources/` 包含 SwiftUI 客户端、菜单栏和桌面交互。
- `src/zhidian/` 包含本地任务服务、模型适配、语音和安全检查。
- `protocol/`、`tests/` 和 `app/Tests/` 包含通信规范、回归测试和示例数据。

本仓库聚焦 macOS 中文客户端，保留部分 Freefall 命令名、配置名与通信协议。感谢 [Freefall](https://github.com/walidboulanouar/freefall) 原作者及贡献者。代码按 [MIT 许可证](LICENSE) 分发。
