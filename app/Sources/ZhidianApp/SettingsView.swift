import ZhidianClient
import ZhidianCore
import SwiftUI

/// Settings: 800 x 596, sidebar + grouped forms.
struct SettingsView: View {
    enum Pane: String, CaseIterable, Identifiable {
        case general = "General", voice = "Voice", models = "Models", safety = "Safety", shortcuts = "Shortcuts", privacy = "Privacy", about = "About"
        var id: String { rawValue }
        var icon: (String, Color) {
            switch self {
            case .general: return ("gearshape.fill", .gray)
            case .voice: return ("mic.fill", P.canopy)
            case .models: return ("cpu", P.sky)
            case .safety: return ("shield.fill", P.hold)
            case .shortcuts: return ("command", .gray)
            case .privacy: return ("lock.fill", P.landed)
            case .about: return ("info", .gray)
            }
        }
    }

    @ObservedObject var state: AppState
    @ViewState var pane: Pane? = .general
    @StateObject var mic = MicrophonePermission()
    @StateObject var appNotes = AppNotesModel()
    @ViewState var reportNote: String?
    @ViewState var noteApp = ""
    @ViewState var noteText = ""
    /// The app whose notes Remove is about to delete (asks first).
    @ViewState var removeNotesApp: String?

    var body: some View {
        NavigationSplitView {
            List(selection: $pane) {
                HStack(spacing: 9) {
                    BrandMark(size: 24)
                    Text(L10n.tr("FlyingFree")).font(.system(size: 18, weight: .semibold))
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
                ForEach(Pane.allCases) { p in
                Label {
                    Text(L10n.tr(p.rawValue)).font(T.body.weight(pane == p ? .semibold : .regular))
                } icon: {
                    Image(systemName: p.icon.0).font(.system(size: 14, weight: .medium)).symbolRenderingMode(.hierarchical)
                        .frame(width: 22, height: 22)
                }
                .padding(.vertical, 5).tag(p)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(174)
        } detail: {
            Group {
                switch pane ?? .general {
                case .general: general
                case .models: models
                case .safety: safety
                case .privacy: privacy
                case .shortcuts: shortcuts
                case .voice: voice
                case .about: about
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(P.surfaceSunken)
            .font(T.body)
            .toggleStyle(CanopySwitch())
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack(spacing: 11) {
                    Image(systemName: (pane ?? .general).icon.0)
                        .font(.system(size: 17, weight: .medium)).foregroundStyle(P.accent)
                        .frame(width: 34, height: 34)
                        .background(P.canopySoft, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityHidden(true)
                    Text(L10n.tr((pane ?? .general).rawValue))
                        .font(.system(size: 21, weight: .semibold)).foregroundStyle(P.ink)
                        .contentTransition(.opacity)
                    Spacer()
                }
                .padding(.horizontal, Theme.Space.s24).padding(.vertical, 12)
                .background(.regularMaterial)
                .overlay(alignment: .bottom) { Divider() }
                .animation(Theme.Motion.snappy, value: pane)
            }
        }
        .tint(P.canopy)
        .frame(width: 800, height: 596)
    }

    var general: some View {
        Form {
            Section(header: FormHeader(L10n.tr("Behaviour"))) {
                LabeledContent(L10n.tr("Input mode")) {
                    ModeSegments(mode: state.modePick, driveAllowed: state.driveConsent).frame(width: 320)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(L10n.tr("Speed")).accessibilityHidden(true)
                        Spacer()
                        Text(L10n.tr("Careful")).font(T.caption).foregroundStyle(P.ink3)
                        Slider(value: $state.speed, in: 0...1, step: 0.5).frame(width: 150)
                            .accessibilityLabel(L10n.tr("Speed"))
                        Text(L10n.tr("Fast")).font(T.caption).foregroundStyle(P.ink3)
                    }
                    Text(L10n.tr("Careful waits for the screen to settle after every step.")).font(T.callout).foregroundStyle(P.ink2)
                }
                Toggle(L10n.tr("Show the buddy"), isOn: $state.showBuddy)
                Toggle(L10n.tr("Follow my cursor when idle"), isOn: $state.followCursor)
            }
            Section(header: FormHeader(L10n.tr("Drawing on screen"))) {
                Toggle(isOn: $state.drawingOn) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Let FlyingFree draw on my screen"))
                        Text(L10n.tr("Boxes, arrows, numbered steps, notes and written answers. Esc clears them; click one to dismiss it."))
                            .font(T.callout).foregroundStyle(P.ink2)
                    }
                }
                Toggle(isOn: $state.drawingsVisible) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Let the model see its drawings"))
                        Text(L10n.tr("On: the drawings are in the screenshots, so the model can check where it drew. Private mode never includes them."))
                            .font(T.callout).foregroundStyle(P.ink2)
                    }
                }
                BrandSegments(label: L10n.tr("Pointer speed"), selection: $state.cursorSpeed,
                              choices: Theme.Buddy.Speed.allCases) { speed in
                    switch speed {
                    case .slow: L10n.tr("Slow")
                    case .normal: L10n.tr("Normal")
                    case .fast: L10n.tr("Fast")
                    }
                }
            }
            startupSection
            safetySection
            brainSection
            Section(header: FormHeader(L10n.tr("Setup"))) {
                LabeledContent(L10n.tr("Onboarding")) {
                    Button(L10n.tr("Run onboarding again")) { state.runOnboarding() }
                        .accessibilityHint(L10n.tr("Opens the first-run setup from the start. Your settings and consent stay."))
                }
            }
        }
    }

    var safetySection: some View {
        Section(header: FormHeader(L10n.tr("Safety"))) {
            Toggle(isOn: $state.confirmRisky) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Ask before sending, deleting, paying or entering a password"))
                    Text(L10n.tr("Off: FlyingFree asks only before quitting an app or closing a window or tab.")).font(T.callout).foregroundStyle(P.ink2)
                }
            }
            Stepper(value: $state.countdown, in: 1...10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack { Text(L10n.tr("Countdown")); Spacer(); Text(L10n.tr("@1 s", "\(state.countdown)")).font(T.mono.monospacedDigit()).foregroundStyle(P.ink2) }
                    Text(L10n.tr("How long a confirmation waits. If you don't choose Now, FlyingFree does not do it.")).font(T.callout).foregroundStyle(P.ink2)
                }
            }
            Toggle(isOn: $state.driveConsent) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Allow Drive mode"))
                    Text(L10n.tr("Drive uses your real mouse and keyboard. Press Esc twice to stop.")).font(T.callout).foregroundStyle(P.ink2)
                }
            }
            LabeledContent(L10n.tr("Stop")) { Text(L10n.tr("Esc twice, always on")).foregroundStyle(P.ink2) }
            VStack(alignment: .leading, spacing: 4) {
                BrandSegments(label: L10n.tr("Pointer tolerance"), selection: $state.pointerTolerance,
                              choices: PointerTolerance.allCases, title: { $0.title })
                Text(state.pointerTolerance.note + L10n.tr(" Used in Drive and Dry-run.")).font(T.callout).foregroundStyle(P.ink2)
            }
        }
    }

    var brainSection: some View {
        Section(header: FormHeader(L10n.tr("Brain"))) {
            LabeledContent(L10n.tr("Service address")) {
                HStack(spacing: 8) {
                    statusDot
                    TextField("", text: $state.brainURL).font(T.mono).textFieldStyle(.roundedBorder).frame(width: 230)
                    if state.offersRetry { Button(L10n.tr("Retry")) { state.connect() } }
                }
            }
            if let remote = state.remoteBrainNote, state.brainNote?.hasPrefix(remote) != true {
                Label(remote, systemImage: "network").font(T.callout).foregroundStyle(P.ink)
            }
            if let note = state.brainNote {
                Text(note).font(T.callout).foregroundStyle(P.ink2).textSelection(.enabled)
            }
            if let host = state.lanHostAwaitingAllow {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("Plain ws:// to @1 is unencrypted: anyone on your network could see your screen frames.", "\(host)"))
                        .font(T.callout).foregroundStyle(P.ink2)
                    Button(L10n.tr("Allow plain ws:// to @1", "\(host)")) {
                        state.allowedLANBrainHost = host
                        state.connect()
                    }
                }
            }
            Toggle(isOn: $state.autoStartBrain) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Start the brain automatically"))
                    Text(L10n.tr("When nothing answers at a local brain URL, FlyingFree starts one with your model and keys."))
                        .font(T.callout).foregroundStyle(P.ink2)
                }
            }
            ModelSelector(state: state)
            ChatGPTPlanRow(state: state)
        }
    }

    var statusDot: some View {
        let (text, color): (String, Color) = {
            switch state.status {
            case .connected: return (L10n.tr("Connected"), P.landed)
            case .connecting: return (L10n.tr("Connecting"), P.hold)
            case .unreachable: return (L10n.tr("Not reachable"), P.cutaway)
            case .off: return (L10n.tr("Not connected"), P.ink3)
            }
        }()
        return HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(T.caption).foregroundStyle(P.ink2)
        }
    }

    @ViewState var keyDraft = KeychainDraft()
    @ViewState var keyAccount = "OPENAI_API_KEY"

    var models: some View {
        Form {
            brainSection
            Section(header: FormHeader(L10n.tr("API keys"))) {
                Text("蚂蚁数科和自定义中转站请在上方「服务商」中直接配置。其他国内服务商请先在下方验证密钥。")
                    .font(T.callout).foregroundStyle(P.ink2)
                Picker(L10n.tr("Key"), selection: $keyAccount) {
                    ForEach(BrainLaunch.providers, id: \.name) { option in
                        if let account = option.keyAccount, option.gateway == nil {
                            Text(KeyCheck.requiresCatalog(option) ? "\(option.name) · \(account)" : account)
                                .font(T.mono).tag(account)
                        }
                    }
                }
                .onChange(of: keyAccount) { _, _ in
                    keyDraft = KeychainDraft()
                }
                if let option = BrainLaunch.providers.first(where: { $0.keyAccount == keyAccount }),
                   KeyCheck.requiresCatalog(option) {
                    CatalogKeyField(state: state, provider: option).id(option.vendor)
                } else if KeychainStore.has(account: keyAccount) && !keyDraft.replacing {
                    LabeledContent(L10n.tr("Saved in Keychain")) {
                        Button(L10n.tr("Replace")) { keyDraft.beginReplacement() }
                    }
                } else {
                    HStack {
                        SecureField(L10n.tr("Paste the key"), text: $keyDraft.value)
                        Button(L10n.tr("Save")) {
                            if keyDraft.save(using: { KeychainStore.save($0, account: keyAccount) }) {
                                state.keySaved(account: keyAccount)
                            }
                        }.disabled(!keyDraft.canSave)
                    }
                }
                if keyDraft.saveFailed { Text(L10n.tr("Could not save to Keychain. Try again.")).foregroundStyle(.red) }
                Text(L10n.tr("Keys stay in your login Keychain. FlyingFree hands the selected model's key (and the OpenAI key, for voice) only to the brain it starts on this Mac, as that process's environment: never over the network, never to files or logs. Saving a key or changing the model restarts that brain. A brain you start yourself, or a remote one, uses its own environment."))
                    .font(T.callout).foregroundStyle(P.ink2)
            }
        }
    }

    var safety: some View { Form { safetySection } }

    var privacy: some View {
        Form {
            Section(header: FormHeader(L10n.tr("What leaves your Mac"))) {
                Picker(L10n.tr("Share"), selection: $state.captureMode) {
                    Text(L10n.tr("Whole screen")).tag(CaptureMode.screen)
                    Text(L10n.tr("Private mode: one app")).tag(CaptureMode.app)
                }
                if state.captureMode == .app {
                    Picker(L10n.tr("App to share"), selection: $state.privateApp) {
                        Text(L10n.tr("Pick an app")).tag("")
                        ForEach(Self.appChoices(state.privateApp), id: \.self) { Text($0).tag($0) }
                    }
                }
                Text(state.sendingText + "。").font(T.callout).foregroundStyle(P.ink2)
                Text(state.captureMode == .screen
                     ? L10n.tr("Every window on the display you are using streams to the model while FlyingFree runs, plus the text and controls of the app you ask FlyingFree to use, even when another window covers it, and your voice.")
                     : L10n.tr("Only that app's windows are sent; everything else is blacked out, and FlyingFree reads and acts in that app only."))
                    .font(T.callout).foregroundStyle(P.ink2)
                if state.companion.memoryEnabled {
                    Text(state.shownRecipients.isEmpty ? Disclosure.memoryLocal : Disclosure.memorySent)
                        .font(T.callout).foregroundStyle(P.ink2)
                }
                if appNotes.answer.enabled, !appNotes.answer.apps.isEmpty {
                    Text(Disclosure.appNotesLine(recipient: state.notesRecipient))
                        .font(T.callout).foregroundStyle(P.ink2)
                }
            }
            Section(header: FormHeader(L10n.tr("What the model sees"))) {
                Toggle(L10n.tr("Let the model see FlyingFree"), isOn: $state.letModelSeeFlyingFree)
                Text(L10n.tr("Off: the buddy, pills and popover are hidden from screen capture.")).font(T.callout).foregroundStyle(P.ink2)
                Toggle(L10n.tr("Hide password managers"), isOn: $state.hidePasswordManagers)
                Text(L10n.tr("On: the visible part of 1Password, Bitwarden, KeePassXC, KeePassium, Strongbox, MacPass, Dashlane, LastPass, Proton Pass, Keychain Access, Passwords and password prompt windows is black in every frame. Browser extension popups are not covered."))
                    .font(T.callout).foregroundStyle(P.ink2)
            }
            memorySection
            appNotesSection
            Section(header: FormHeader(L10n.tr("Permissions"))) {
                let granted = state.currentPermissions()
                permissionRow(L10n.tr("Screen Recording"), granted.screenRecordingWorks) {
                    PermissionsModel.open("Privacy_ScreenCapture")
                }
                permissionRow(ControlPermission.name(), granted.accessibility) {
                    PermissionsModel.open("Privacy_Accessibility")
                }
                if let note = ControlPermission.note() {
                    Text(note).font(T.callout).foregroundStyle(P.ink2)
                }
                if let stale = InputReadiness.staleGrantNote(granted) {
                    Text(stale).font(T.callout).foregroundStyle(P.ink2)
                }
                permissionRow(L10n.tr("Microphone"), mic.status == .authorized,
                              button: mic.status == .notDetermined ? L10n.tr("Allow") : L10n.tr("Open")) {
                    Task { await mic.resolve { PermissionsModel.open("Privacy_Microphone") } }
                }
                .disabled(mic.requesting)
                .onAppear { mic.refresh() }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    mic.refresh()
                }
            }
        }
    }

    /// Running apps for the Private mode picker, keeping the saved one listed.
    static func appChoices(_ saved: String) -> [String] {
        var apps = AppState.shareableApps()
        if !saved.isEmpty, !apps.contains(saved) { apps.insert(saved, at: 0) }
        return apps
    }

    func permissionRow(_ name: String, _ ok: Bool, button: String = L10n.tr("Open"), action: @escaping () -> Void) -> some View {
        LabeledContent(name) {
            HStack {
                Image(systemName: ok ? "checkmark.circle.fill" : "circle").foregroundStyle(ok ? P.landed : P.ink3)
                Button(button, action: action)
            }
        }
    }

    var shortcuts: some View {
        Form {
            Section(header: FormHeader(L10n.tr("Keys"))) {
                LabeledContent(L10n.tr("Push to talk (hold)")) {
                    ShortcutRecorder(current: state.companion.talk, others: [state.companion.stop, state.companion.open],
                                     clearable: false) { s in
                        if let s { state.companion.talk = s }
                    }
                }
                LabeledContent(L10n.tr("Open the command box")) {
                    ShortcutRecorder(current: state.companion.open, others: [state.companion.talk, state.companion.stop],
                                     clearable: true) { s in
                        state.companion.open = s
                    }
                }
                if let note = state.openShortcutNote { Text(note).font(T.callout).foregroundStyle(P.cutaway) }
                LabeledContent(L10n.tr("Stop everything")) { Keycap(text: L10n.tr("Esc Esc")) }
                LabeledContent(L10n.tr("Also stop with")) {
                    ShortcutRecorder(current: state.companion.stop, others: [state.companion.talk, state.companion.open],
                                     clearable: true) { s in
                        state.companion.stop = s
                    }
                }
                LabeledContent(L10n.tr("Confirm / cancel")) { HStack { Keycap(text: L10n.tr("Return")); Keycap(text: "Esc") } }
                if let note = state.shortcutNote { Text(note).font(T.callout).foregroundStyle(P.cutaway) }
                Text(L10n.tr("Esc twice always stops everything and cannot be changed. Shortcuts macOS already uses (Spotlight, screenshots, app switching and others) are refused."))
                    .font(T.callout).foregroundStyle(P.ink2)
                if state.companion.talk != .defaultTalk {
                    Button(L10n.tr("Restore ⌃Space")) { state.companion.talk = .defaultTalk }.buttonStyle(LinkButton())
                }
            }
        }
    }

    @ViewState var microphoneList: [AudioInputDevice] = []

    var voice: some View {
        Form {
            Section(header: FormHeader(L10n.tr("Voice"))) {
                Picker(L10n.tr("Microphone"), selection: Binding(get: { state.companion.microphoneUID ?? "" },
                                                        set: { state.companion.microphoneUID = $0.isEmpty ? nil : $0 })) {
                    Text(L10n.tr("System default")).tag("")
                    ForEach(microphoneList) { Text($0.name).tag($0.uid) }
                    if let uid = state.companion.microphoneUID, MicrophoneChoice.resolve(uid: uid, in: microphoneList) == nil {
                        Text(L10n.tr("Not connected (system default)")).tag(uid)
                    }
                }
                LabeledContent(L10n.tr("Format")) { Text(L10n.tr("24 kHz mono, 40 ms chunks")).font(T.mono).foregroundStyle(P.ink2) }
                Text(L10n.tr("The microphone opens while you hold the talk keys, and stays open while Live is on. A chosen microphone that is unplugged falls back to the system default."))
                    .font(T.callout).foregroundStyle(P.ink2)
            }
            Section(header: FormHeader(L10n.tr("Speech to text"))) {
                Toggle(isOn: Binding(get: { state.voiceLocal }, set: { on in state.setVoiceLocal(on) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Voice stays on this Mac"))
                        Text(L10n.tr("Your speech is turned into text by a Whisper server on this Mac (@1), never sent to a cloud service. The text of your request still goes to the model you picked. Live mode stays off while this is on, because it streams your voice to its model. Set up the server once: the README section Voice that stays on your Mac.", "\(BrainLaunch.Voice.localURL)"))
                            .font(T.callout).foregroundStyle(P.ink2)
                        if let m = LocalSpeechModel.named(state.speechModel) {
                            // The model wins over this switch, so off here does not mean Live can start.
                            Text(L10n.tr("@1 is picked below, in Speech recognition. Live mode stays off while it is, even with this switch off.", "\(m.name)"))
                                .font(T.callout).foregroundStyle(P.ink2)
                        }
                    }
                }
                Picker(L10n.tr("Language"), selection: Binding(get: { state.voiceLanguage }, set: { code in
                    state.voiceLanguage = code
                    state.brainSettingsChanged()
                })) {
                    ForEach(BrainLaunch.Voice.languages, id: \.code) { Text($0.name).tag($0.code) }
                }
                Text(L10n.tr("The language you speak. It goes to speech to text and tells the model how to read your request. Applies to the brain FlyingFree starts."))
                    .font(T.callout).foregroundStyle(P.ink2)
            }
            SpeechRecognitionSection(state: state)
            // Only chooses an output voice: hidden while FlyingFree does not speak back.
            if FlyingFree.voiceOutput { spokenReplies }
        }
        .onAppear { microphoneList = state.microphones.inputDevices() }
    }

    @ViewBuilder var spokenReplies: some View {
        Section(header: FormHeader(L10n.tr("Spoken replies"))) {
            Toggle(isOn: $state.voiceOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Speak replies"))
                    Text(L10n.tr("Off by default. Answers are always written on screen; this reads them out loud too."))
                        .font(T.callout).foregroundStyle(P.ink2)
                }
            }
            Picker(L10n.tr("Voice engine"), selection: $state.voiceEngine) {
                Text(L10n.tr("On this Mac")).tag(SpeechSettings.Engine.system)
                Text(L10n.tr("OpenAI (cloud)")).tag(SpeechSettings.Engine.openai)
            }
            .disabled(!state.voiceOn)
            .onChange(of: state.voiceEngine) { _, _ in state.voiceName = "" }
            Picker(L10n.tr("Voice"), selection: $state.voiceName) {
                Text(L10n.tr("Default")).tag("")
                if state.voiceEngine == .system {
                    ForEach(SystemSpeech.voices, id: \.id) { v in Text(v.name).tag(v.id) }
                } else {
                    ForEach(SpeechSettings.cloudVoices, id: \.self) { Text($0.capitalized).tag($0) }
                }
            }
            .disabled(!state.voiceOn)
            HStack {
                Text(L10n.tr("Rate")).accessibilityHidden(true)
                Spacer()
                Text(L10n.tr("Slow")).font(T.caption).foregroundStyle(P.ink3)
                Slider(value: $state.voiceRate, in: 0...1).frame(width: 150)
                    .accessibilityLabel(L10n.tr("Speech rate"))
                Text(L10n.tr("Fast")).font(T.caption).foregroundStyle(P.ink3)
            }
            .disabled(!state.voiceOn)
            LabeledContent(L10n.tr("Test")) {
                Button(L10n.tr("Play a test reply")) { state.playTestReply() }
                    .accessibilityHint(L10n.tr("Speaks one sample line in the chosen voice. No microphone needed."))
            }
            .disabled(!state.voiceOn)
            Text(state.voiceEngine == .system
                 ? L10n.tr("Spoken on this Mac: no key, nothing leaves your computer. The talk keys or Esc stop it at once.")
                 : (KeychainStore.has(account: "OPENAI_API_KEY")
                    ? L10n.tr("Each reply's text goes to OpenAI with your OpenAI key and plays as it streams. The talk keys or Esc stop it at once.")
                    : L10n.tr("Needs an OpenAI key (Settings > Models). Until then replies are spoken on this Mac.")))
                .font(T.callout).foregroundStyle(P.ink2)
        }
    }

    @ViewState var launchAtLogin = false
    @ViewState var launchNote: String?

    var startupSection: some View {
        Section(header: FormHeader(L10n.tr("Startup"))) {
            Toggle(L10n.tr("Open FlyingFree at login"), isOn: Binding(get: { launchAtLogin }, set: { on in
                state.loginItem.set(on)
                launchAtLogin = state.loginItem.isOn
                launchNote = state.loginItem.note
            }))
            if let launchNote { Text(launchNote).font(T.callout).foregroundStyle(P.ink2) }
            Toggle(isOn: $state.updateDaily) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Check for updates once a day"))
                    Text(L10n.tr("Asks GitHub for a newer signed release and only tells you; nothing downloads without your OK. Off: FlyingFree checks only when you pick Check for Updates in the menu-bar icon's right-click menu."))
                        .font(T.callout).foregroundStyle(P.ink2)
                }
            }
        }
        .onAppear {
            launchAtLogin = state.loginItem.isOn
            launchNote = state.loginItem.note
        }
    }

    @ViewState var memoryContents = MemoryStore.Contents()

    var memorySection: some View {
        Section(header: FormHeader(L10n.tr("Memory"))) {
            Toggle(isOn: $state.companion.memoryEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Remember my recent tasks and preferences"))
                    Text(L10n.tr("Kept only on this Mac in ~/.flyingfree/memory.json (readable by you alone). A short summary goes to the model you picked with each request, so it plans with your context. Nothing else leaves the Mac."))
                        .font(T.callout).foregroundStyle(P.ink2)
                }
            }
            if memoryContents.isEmpty {
                Text(L10n.tr("Nothing remembered yet.")).font(T.callout).foregroundStyle(P.ink3)
            } else {
                ForEach(memoryContents.preferences) { e in
                    LabeledContent(L10n.tr("Preference")) { Text(e.text).font(T.callout).lineLimit(2).textSelection(.enabled) }
                }
                ForEach(memoryContents.tasks) { e in
                    LabeledContent(L10n.tr("Task")) { Text(e.text).font(T.callout).lineLimit(1).truncationMode(.middle).textSelection(.enabled) }
                }
            }
            Button(L10n.tr("Clear memory")) {
                state.clearMemory()
                memoryContents = state.memory.load()
            }
            .disabled(memoryContents.isEmpty)
        }
        .onAppear { memoryContents = state.memory.load() }
    }

    /// Per-app notes (#143): the brain keeps them and sends an app's notes
    /// only while that app is the one FlyingFree works in or the one in front.
    var appNotesSection: some View {
        Section(header: FormHeader(L10n.tr("Notes for one app"))) {
            Text(L10n.tr("Instructions the model follows in one app only, such as how to sign emails in your mail app. An app's notes are sent only with requests while that app is the one FlyingFree works in or the one in front, never for other apps. They never turn confirmations off."))
                .font(T.callout).foregroundStyle(P.ink2)
            Text(Disclosure.appNotesLine(recipient: state.notesRecipient)).font(T.callout).foregroundStyle(P.ink2)
            if !appNotes.answer.enabled {
                Text(L10n.tr("Notes are off in the brain's config (app_notes = false), so none are sent."))
                    .font(T.callout).foregroundStyle(P.ink3)
            }
            ForEach(appNotes.answer.appNames, id: \.self) { app in
                LabeledContent(app) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            // Keyed by position, never by the text: two equal notes
                            // would make SwiftUI log a fault that quotes them.
                            ForEach(Array((appNotes.answer.apps[app] ?? []).enumerated()), id: \.offset) { _, line in
                                Text(line).font(T.callout).lineLimit(2).textSelection(.enabled)
                            }
                        }
                        Button(L10n.tr("Remove")) { removeNotesApp = app }
                            .disabled(appNotes.working)
                    }
                }
            }
            Picker(L10n.tr("App"), selection: $noteApp) {
                Text(L10n.tr("Choose a running app")).tag("")
                ForEach(AppNotesModel.noteChoices(running: appNotes.choices,
                                                  saved: appNotes.answer.appNames,
                                                  selected: noteApp), id: \.self) { Text($0).tag($0) }
            }
            TextField(L10n.tr("Note"), text: $noteText, prompt: Text(L10n.tr("One line, up to 200 characters")))
            Button(L10n.tr("Add note")) {
                let app = noteApp, note = noteText
                appNotes.add(app: app, note: note) { ok in
                    if ok, noteApp == app, noteText == note { noteText = "" }
                }
            }
            .disabled(appNotes.working || noteApp.isEmpty || noteText.trimmingCharacters(in: .whitespaces).isEmpty)
            if let why = appNotes.error { Text(L10n.message(why)).font(T.callout).foregroundStyle(.red) }
        }
        .confirmationDialog(
            L10n.tr("Remove all notes for @1?", "\(removeNotesApp ?? L10n.tr("this app"))"),
            isPresented: Binding(get: { removeNotesApp != nil }, set: { if !$0 { removeNotesApp = nil } }),
            titleVisibility: .visible
        ) {
            Button(L10n.tr("Remove all notes"), role: .destructive) {
                if let app = removeNotesApp { appNotes.remove(app: app) }
                removeNotesApp = nil
            }
            Button(L10n.tr("Cancel"), role: .cancel) { removeNotesApp = nil }
        } message: {
            Text(L10n.tr("Every note for this app is deleted. This cannot be undone."))
        }
        .onAppear {
            appNotes.refreshChoices()
            appNotes.refresh()
        }
    }

    var about: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    BrandMark(size: 36)
                    VStack(alignment: .leading) {
                        Text(L10n.tr("FlyingFree")).font(T.title)
                        Text(L10n.tr("Version @1. Open source, model-agnostic.", "\(FlyingFree.version)")).font(T.callout).foregroundStyle(P.ink2)
                    }
                }
            }
            Section(header: FormHeader(L10n.tr("Something not working?"))) {
                HStack {
                    Button(L10n.tr("Copy a report")) { reportNote = state.pasteboard.write(state.diagnosticReport()) ? L10n.tr("Copied") : L10n.tr("Could not copy") }
                    if let reportNote { Text(reportNote).font(T.caption).foregroundStyle(P.ink2) }
                }
                Text(DiagnosticReport.contents).font(T.callout).foregroundStyle(P.ink2)
            }
        }
    }
}


private struct ModelSelector: View {
    @ObservedObject var state: AppState
    @ViewState private var editing: Gateway?
    var body: some View {
        let provider = BrainLaunch.provider(named: state.provider)
        let gateway = editing ?? provider.gateway
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: Theme.Space.s16) {
                VStack(alignment: .leading, spacing: 7) {
                    Label(L10n.tr("Provider"), systemImage: "square.stack.3d.up")
                        .font(T.label).foregroundStyle(P.ink2)
                    Picker(L10n.tr("Provider"), selection: Binding(
                        get: { editing?.name ?? state.provider }, set: { name in
                            editing = BrainLaunch.provider(named: name).gateway
                            if editing == nil { state.chooseModel(name) }
                        })) {
                        ForEach(BrainLaunch.providers.filter {
                            KeyCheck.selectable($0, hasKey: state.keyIsSaved) || $0.name == state.provider
                        }, id: \.name) { option in
                            Text(L10n.tr(option.name)).tag(option.name)
                        }
                    }
                    .labelsHidden().pickerStyle(.menu).frame(width: 154)
                }
                if gateway == nil {
                    VStack(alignment: .leading, spacing: 7) {
                        Label(L10n.tr("Model name"), systemImage: "cpu")
                            .font(T.label).foregroundStyle(P.ink2)
                        TextField(L10n.tr("Model name"), text: $state.model, prompt: Text(provider.defaultModel))
                            .labelsHidden().multilineTextAlignment(.leading)
                            .accessibilityLabel(L10n.tr("Model name"))
                            .font(.system(size: 12, design: .monospaced)).textFieldStyle(.roundedBorder)
                            .onSubmit { state.brainSettingsChanged() }
                            .help(provider.resolvedModel(state.model))
                            .disabled(KeyCheck.requiresCatalog(provider))
                    }
                } else if let editing, editing.name != state.provider {
                    Text("保存前仍使用" + L10n.tr(state.provider)).font(T.callout).foregroundStyle(P.ink2)
                        .padding(.top, 24)
                }
            }
            if let gateway {
                GatewayForm(state: state, gateway: gateway) { editing = nil }.id(gateway)
            } else {
                ModelPicksNote(provider: state.provider, model: state.model)
            }
        }
        .onChange(of: state.provider) { _, _ in editing = nil }
        .padding(.vertical, Theme.Space.s6)
    }
}
