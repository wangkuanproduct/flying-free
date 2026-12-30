import ZhidianClient
import ZhidianCore
import SwiftUI

typealias P = Theme.Palette
typealias T = Theme.Typography

enum BrandAssets {
    static let mark = image("BrandMark")
    static let template = image("BrandTemplate")

    private static func image(_ name: String) -> NSImage {
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let image = NSImage(contentsOf: url) { return image }
        // SwiftPM runs without a macOS app bundle.
        return NSImage(systemSymbolName: "paperplane.fill", accessibilityDescription: nil)!
    }
}

struct BrandMark: View {
    var size: CGFloat = 16
    var body: some View {
        Image(nsImage: BrandAssets.mark)
            .resizable().interpolation(.high).scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct Keycap: View {
    let text: String
    var lit = false
    var body: some View {
        Text(text)
            .font(T.mono)
            .foregroundStyle(P.ink2)
            .padding(.horizontal, 6)
            .frame(height: 20)
            .background(RoundedRectangle(cornerRadius: 5).fill(P.surface))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(lit ? P.canopy : P.hairlineStrong, lineWidth: lit ? 1.5 : 0.5))
    }
}

/// Dry-run | Background | Drive | Guide, styled like the mock (white selected segment on a sunken track).
struct ModeSegments: View {
    @Binding var mode: InputMode
    var driveAllowed: Bool
    var body: some View {
        HStack(spacing: 2) {
            ForEach(InputMode.allCases, id: \.self) { m in
                let disabled = m == .drive && !driveAllowed
                Button { if !disabled { mode = m } } label: {
                    Label {
                        Text(m.title)
                    } icon: {
                        Image(systemName: m.symbol).font(.system(size: 11))
                    }.labelStyle(.titleAndIcon)
                        .font(.system(size: 12, weight: mode == m ? .semibold : .regular))
                        .foregroundStyle(disabled ? P.ink3 : (mode == m ? P.accent : P.ink2))
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background {
                            if mode == m {
                                RoundedRectangle(cornerRadius: Theme.Radius.segment).fill(P.surface)
                                    .shadow(color: .black.opacity(0.08), radius: 1.5, y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(disabled ? L10n.tr("Turn on Allow Drive mode in Settings first") : m.note)
                .accessibilityLabel(m.title)
                .accessibilityAddTraits(mode == m ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 9).fill(P.surfaceSunken))
        .animation(Theme.Motion.snappy, value: mode)
    }
}

extension AppState {
    /// The mode pickers' binding: a change there is the user's pick (chooseMode).
    var modePick: Binding<InputMode> {
        Binding(get: { self.mode }, set: { self.chooseMode($0) })
    }
}

extension InputMode {
    var symbol: String {
        switch self {
        case .dryRun: return "play.rectangle"
        case .background: return "square.stack"
        case .drive: return "cursorarrow"
        case .guide: return "map"
        }
    }
    var title: String {
        switch self {
        case .dryRun: return L10n.tr("Dry-run")
        case .background: return L10n.tr("Background")
        case .drive: return L10n.tr("Drive")
        case .guide: return L10n.tr("Guide")
        }
    }
    var note: String {
        switch self {
        case .dryRun: return L10n.tr("Shows what it would do. Nothing is clicked.")
        case .background: return L10n.tr("Acts in your apps while you keep working. Your pointer stays put.")
        case .drive: return L10n.tr("Uses your real mouse and keyboard. Move to take over.")
        case .guide: return L10n.tr("Explains, points and draws. You do the clicking; it never acts.")
        }
    }
}

/// 16 pt status glyph for a step or task.
struct StepGlyph: View {
    let status: Step.Status
    var time: Double = 0
    var body: some View {
        ZStack {
            switch status {
            case .done:
                Circle().fill(P.canopySoft)
                Image(systemName: "checkmark").font(.system(size: 7.5, weight: .bold)).foregroundStyle(P.canopy)
            case .active:
                Circle().fill(P.canopySoft)
                Circle().fill(P.canopy).frame(width: 6, height: 6)
                    .opacity(Theme.Motion.reduce ? 1 : 0.5 + 0.5 * cos(time * 4))
            case .waiting:
                Circle().stroke(P.hold, lineWidth: 2).padding(2)
            case .todo:
                Circle().stroke(P.ink3, lineWidth: 1).padding(1.5)
            case .failed:
                Circle().fill(P.cutaway.opacity(0.14))
                Image(systemName: "xmark").font(.system(size: 7, weight: .bold)).foregroundStyle(P.cutaway)
            }
        }
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    }
}

struct SectionHeader: View {
    let text: String
    var trailing: AnyView? = nil
    var body: some View {
        HStack {
            Text(text).font(T.label).foregroundStyle(P.ink2)
            Spacer()
            trailing
        }
    }
}

struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.button)
                .fill(P.action))
            .scaleEffect(configuration.isPressed && !Theme.Motion.reduce ? 0.97 : 1)
            .animation(Theme.Motion.snappy, value: configuration.isPressed)
    }
}

struct SecondaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(P.ink)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.button).fill(P.surface))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.button).stroke(P.hairlineStrong, lineWidth: 0.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct LinkButton: ButtonStyle {
    var color: Color = P.ink2
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(T.callout).foregroundStyle(color).opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// macOS applies its own gradient to NSSegmentedControl even with an explicit
/// tint. Draw a flat selection while retaining keyboard and VoiceOver picking.
struct BrandSegments<Value: Hashable>: View {
    let label: String
    @Binding var selection: Value
    let choices: [Value]
    let title: (Value) -> String
    @FocusState private var focused: Value?

    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 0) {
                ForEach(choices, id: \.self) { value in
                    let selected = selection == value
                    Button { selection = value } label: {
                        Text(title(value))
                            .font(.system(size: 12, weight: selected ? .semibold : .regular))
                            .lineLimit(1)
                            .foregroundStyle(selected ? .white : P.ink)
                            .frame(maxWidth: .infinity, minHeight: 24)
                            .background(selected ? P.action : Color.clear,
                                        in: RoundedRectangle(cornerRadius: Theme.Radius.segment - 2))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .focused($focused, equals: value)
                }
            }
            .padding(2)
            .frame(width: 308)
            .background(P.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.segment))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.segment).strokeBorder(P.hairline))
            .onMoveCommand { direction in
                guard let index = choices.firstIndex(of: focused ?? selection),
                      direction == .left || direction == .right else { return }
                let next = index + (direction == .left ? -1 : 1)
                guard choices.indices.contains(next) else { return }
                selection = choices[next]
                focused = selection
            }
        }
        .accessibilityRepresentation {
            Picker(label, selection: $selection) {
                ForEach(choices, id: \.self) { Text(title($0)).tag($0) }
            }.pickerStyle(.segmented)
        }
    }
}

/// Switch tinted Canopy in every window state (the system switch greys out
/// in inactive windows, which reads as "off").
struct CanopySwitch: ToggleStyle {
    var showsLabel = true
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            if showsLabel {
                configuration.label
                Spacer()
            }
            Button { configuration.isOn.toggle() } label: {
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule().fill(configuration.isOn ? P.action : P.ink.opacity(0.12)).frame(width: 32, height: 19)
                    Circle().fill(.white).shadow(color: .black.opacity(0.2), radius: 1, y: 0.5).frame(width: 17, height: 17).padding(1)
                }
                .animation(Theme.Motion.snappy, value: configuration.isOn)
            }
            .buttonStyle(.plain)
        }
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}

struct FormHeader: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(T.label).foregroundStyle(P.ink2) }
}

func formatDuration(_ s: Double) -> String {
    if s < 10 { return String(format: L10n.tr("%.1f s"), s) }
    if s < 60 { return String(format: L10n.tr("%.0f s"), s) }
    if s < 3600 { return String(format: L10n.tr("%.0f min"), s / 60) }
    return String(format: L10n.tr("%.0f h"), s / 3600)
}
