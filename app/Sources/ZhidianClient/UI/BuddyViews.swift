import ZhidianCore
import AppKit
import SwiftUI

/// Legacy shape retained for clients using the original geometry.
public struct DropShape: Shape {
    public init() {}
    public func path(in rect: CGRect) -> Path {
        let k = rect.width / 28
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * k, y: rect.minY + y * k) }
        var path = Path()
        path.move(to: p(3, 3))
        path.addLine(to: p(18.43, 7.34))
        let c = p(16, 16)
        let a0 = atan2(7.34 - 16, 18.43 - 16)
        let a1 = atan2(18.43 - 16, 7.34 - 16)
        path.addArc(center: c, radius: 9 * k, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// A rounded arrow in the existing 28 pt coordinate system. The diagonal
/// nose is tangent at (3, 3), independently of the optical glyph centre.
struct PointerShape: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / Theme.Buddy.size
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * unit, y: rect.minY + y * unit)
        }
        var path = Path()
        path.move(to: point(3, 3))
        path.addQuadCurve(to: point(5.6, 2.55), control: point(3.85, 2.15))
        path.addLine(to: point(23.85, 7.95))
        path.addCurve(to: point(24.4, 12.2), control1: point(26.12, 8.62), control2: point(26.42, 11.04))
        path.addLine(to: point(17.9, 15.95))
        path.addQuadCurve(to: point(15.95, 17.9), control: point(16.65, 16.65))
        path.addLine(to: point(12.2, 24.4))
        path.addCurve(to: point(7.95, 23.85), control1: point(11.04, 26.42), control2: point(8.62, 26.12))
        path.addLine(to: point(2.55, 5.6))
        path.addQuadCurve(to: point(3, 3), control: point(2.15, 3.85))
        path.closeSubpath()
        return path
    }
}

/// A tinted material under a soft highlight. Keep the point and rim opaque
/// enough to read on busy backgrounds and honour Reduce Transparency.
private struct PointerGlass: View {
    private static let forceSolid = ProcessInfo.processInfo.environment["FLYINGFREE_SOLID"] == "1"
    let state: BuddyState
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var colors: (rim: Color, center: Color) {
        switch state {
        case .waiting, .paused: return (Theme.Palette.hold, Theme.Palette.hold)
        case .error: return (Theme.Palette.cutaway, Theme.Palette.cutaway)
        default: return (Theme.Buddy.blue, Theme.Buddy.centerBlue)
        }
    }

    var body: some View {
        let shape = PointerShape()
        let (tint, center) = colors
        let solid = reduceTransparency || contrast == .increased || Theme.Accessibility.reduceTransparency
            || Theme.Accessibility.increaseContrast || Self.forceSolid
        ZStack {
            if !solid {
                // Retain real transparency even when a borderless overlay has no in-window backdrop.
                shape.fill(.ultraThinMaterial).opacity(0.38)
            }
            shape.fill(LinearGradient(stops: [
                .init(color: tint, location: 0.08),
                .init(color: center.opacity(solid ? 1 : 0.62), location: 0.42),
                .init(color: tint.opacity(solid ? 1 : 0.92), location: 0.75)
            ], startPoint: .topLeading, endPoint: .bottomTrailing))
            if !solid {
                shape.fill(LinearGradient(colors: [.white.opacity(0.54), .white.opacity(0.12), .clear],
                                          startPoint: .bottomLeading, endPoint: .topTrailing))
            }
            if contrast == .increased || Theme.Accessibility.increaseContrast {
                shape.stroke(Theme.Palette.ink, lineWidth: 2.8)
            }
            shape.stroke(.white.opacity(0.97), lineWidth: 1.45)
        }
    }
}

/// Status symbols sit inside the broad part of the arrow.
struct BuddyGlyph: View {
    let state: BuddyState
    var body: some View {
        Group {
            switch state {
            case .paused, .waiting:
                HStack(spacing: 2.2) {
                    RoundedRectangle(cornerRadius: 0.8).frame(width: 2.2, height: 7)
                    RoundedRectangle(cornerRadius: 0.8).frame(width: 2.2, height: 7)
                }
            case .listening:
                Image(systemName: "waveform").font(.system(size: 9, weight: .bold))
            case .working:
                Image(systemName: "arrow.up.left").font(.system(size: 8, weight: .heavy))
            case .thinking:
                Image(systemName: "sparkles").font(.system(size: 10, weight: .bold))
            case .error:
                Text("!").font(.system(size: 10, weight: .heavy))
            case .done:
                Image(systemName: "checkmark").font(.system(size: 7.5, weight: .heavy))
            default:
                EmptyView()
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.26), radius: 0.8, y: 0.5)
        .position(x: 12.3, y: 12.3)
        .transition(.scale.combined(with: .opacity))
    }
}

/// The companion body with its state effects. 28 x 28, tip at (3, 3).
public struct BuddyView: View {
    public let state: BuddyState
    public var micLevel: Double = 0
    public var time: Double = 0
    public var breath: Double = 0
    public var burst: Double? = nil  // seconds since a done burst started

    public init(state: BuddyState, micLevel: Double = 0, time: Double = 0, breath: Double = 0, burst: Double? = nil) {
        self.state = state
        self.micLevel = micLevel
        self.time = time
        self.breath = breath
        self.burst = burst
    }

    var glow: (Color, CGFloat, CGFloat) {
        switch state {
        case .waiting, .paused: return (Theme.Palette.hold.opacity(0.24), 4, 2)
        case .error: return (Theme.Palette.cutaway.opacity(0.23), 4, 2)
        case .working: return (Theme.Buddy.blue.opacity(0.25), 6, 3)
        default: return (Theme.Buddy.blue.opacity(0.16), 4, 2)
        }
    }

    public var body: some View {
        let reduce = Theme.Motion.reduce
        ZStack {
            if state == .listening {
                let lv = micLevel
                Circle().stroke(Theme.Buddy.blue, lineWidth: 1.6)
                    .frame(width: 22, height: 22)
                    .scaleEffect(reduce ? 1.3 : 1 + lv * 0.9)
                    .opacity(reduce ? 0.2 + lv * 0.5 : 0.55)
                    .position(x: 16, y: 16)
                if !reduce {
                    Circle().stroke(Theme.Buddy.blue, lineWidth: 1.2)
                        .frame(width: 22, height: 22)
                        .scaleEffect(1.3 + lv * 1.3)
                        .opacity(0.22)
                        .position(x: 16, y: 16)
                }
            }
            if let b = burst, b < 0.6 {
                Circle().stroke(Theme.Palette.landed, lineWidth: 2)
                    .frame(width: 22, height: 22)
                    .scaleEffect(0.6 + 1.6 * (b / 0.6))
                    .opacity(0.5 * (1 - b / 0.6))
                    .position(x: 16, y: 16)
            }
            PointerGlass(state: state)
                .compositingGroup()
                .shadow(color: .black.opacity(0.19), radius: 1.8, y: 1.2)
                .shadow(color: glow.0, radius: glow.1, y: glow.2)
            if state == .thinking && !reduce {
                ShimmerBand(time: time).frame(width: 28, height: 28).clipped().mask(PointerShape())
            }
            BuddyGlyph(state: state)
        }
        .frame(width: 28, height: 28)
        .scaleEffect(1 + 0.035 * breath, anchor: UnitPoint(x: 16 / 28, y: 16 / 28))
        .offset(y: -1.5 * breath)
        .animation(.easeInOut(duration: Theme.Duration.fast), value: state)
        .accessibilityHidden(true)
    }
}

/// A light band sweeping across at 115 degrees every 1.1 s.
struct ShimmerBand: View {
    let time: Double
    var body: some View {
        let phase: Double = time.truncatingRemainder(dividingBy: 1.1) / 1.1
        let colors: [Color] = [Color.clear, Color.white.opacity(0.8), Theme.Palette.sky.opacity(0.5), Color.clear]
        let x: CGFloat = -24 + 48 * CGFloat(phase)
        return LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
            .frame(width: 14, height: 48)
            .rotationEffect(.degrees(25))
            .offset(x: x)
            .frame(width: 28, height: 28)
    }
}

/// Capsule under the buddy: state dot, word, stop button.
public struct LabelPill: View {
    public let state: BuddyState
    public let text: String
    public var time: Double = 0
    public var onStop: () -> Void
    /// At least this wide, Stop kept at the trailing edge (BuddyModel.holdWidth).
    public var minWidth: CGFloat?

    public init(state: BuddyState, text: String, time: Double = 0, minWidth: CGFloat? = nil, onStop: @escaping () -> Void) {
        self.state = state
        self.text = text
        self.time = time
        self.minWidth = minWidth
        self.onStop = onStop
    }

    public var body: some View {
        HStack(spacing: 7) {
            Circle().fill(state.dot).frame(width: 6, height: 6)
                .background(Circle().fill(state.dot.opacity(0.16)).padding(-3))
                .opacity(state == .listening && !Theme.Motion.reduce ? 0.55 + 0.45 * cos(2 * .pi * time / 1.2) : 1)
            labelText
                .accessibilityLabel(L10n.tr("FlyingFree, @1", "\(text)"))
            // The word, not only an icon: the way out is obvious (Esc twice
            // does the same through onStop).
            Button(action: onStop) {
                HStack(spacing: 4) {
                    Image(systemName: "stop.fill").font(.system(size: 8)).foregroundStyle(Theme.Palette.cutawayInk)
                    Text(L10n.tr("Stop")).font(Theme.Typography.label).foregroundStyle(Theme.Palette.cutawayInk)
                }
                .padding(.horizontal, 8)
                .frame(minWidth: Self.stopHit, minHeight: Self.stopHit)
                .background(Capsule().fill(Theme.Palette.cutaway.opacity(0.09)))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.tr("Stop FlyingFree"))
            .background(GeometryReader { g in
                Color.clear.preference(key: StopFrameKey.self, value: g.frame(in: .named("overlay")))
            })
        }
        // Its own size always: a held width never squeezes "Stop" to "St…".
        .fixedSize()
        .padding(.leading, 10)
        .padding(.trailing, 2)
        .frame(minWidth: minWidth, alignment: .trailing)
        .frame(height: Self.stopHit + 4)
        .floatingSurface(Capsule(), material: .regularMaterial)
        .fixedSize()
        .accessibilityElement(children: .contain)
    }

    /// The Stop button's hit area, points.
    public static let stopHit: CGFloat = 24

    @ViewBuilder var labelText: some View {
        let t = Text(L10n.tr(text)).font(Theme.Typography.label).foregroundStyle(Theme.Palette.ink)
        if state == .thinking && !Theme.Motion.reduce {
            let phase = time.truncatingRemainder(dividingBy: 1.1) / 1.1
            t.overlay(
                LinearGradient(stops: [.init(color: .clear, location: max(0, phase - 0.25)),
                                       .init(color: Theme.Palette.sky, location: phase),
                                       .init(color: .clear, location: min(1, phase + 0.25))],
                               startPoint: .leading, endPoint: .trailing)
                    .mask(t)
            )
        } else {
            t.contentTransition(.interpolate)
        }
    }
}

/// Countdown ring + summary + Cancel / Now. Replaces the label pill.
public struct ConfirmPill: View {
    public let summary: String
    public let remaining: Double
    public let total: Double
    public var hovering = false
    /// Whether a click on Now counts yet (`BuddyModel.Confirm.armed`); Now
    /// is dimmed until then. It still takes the click, so an ignored one is
    /// logged.
    public var armed = true
    public var onApprove: (BuddyModel.ConfirmSource) -> Void
    public var onCancel: () -> Void

    public init(summary: String, remaining: Double, total: Double, hovering: Bool = false, armed: Bool = true,
                onApprove: @escaping (BuddyModel.ConfirmSource) -> Void, onCancel: @escaping () -> Void)
    {
        self.summary = summary
        self.remaining = remaining
        self.total = total
        self.hovering = hovering
        self.armed = armed
        self.onApprove = onApprove
        self.onCancel = onCancel
    }

    public var body: some View {
        let secs = Int(remaining.rounded(.up))
        HStack(spacing: 8) {
            ZStack {
                Circle().stroke(hovering ? Theme.Palette.hold.opacity(0.2) : Theme.Palette.ink.opacity(0.12), lineWidth: 2.2)
                Circle().trim(from: 0, to: total > 0 ? remaining / total : 0)
                    .stroke(Theme.Palette.hold, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(secs)").font(Theme.Typography.monoStrong).foregroundStyle(Theme.Palette.holdInk)
            }
            .frame(width: 22, height: 22)
            Text(L10n.command(summary)).font(Theme.Typography.label).foregroundStyle(Theme.Palette.ink).lineLimit(2).help(summary)
            Text(L10n.tr("in @1 s", "\(secs)")).font(Theme.Typography.callout.monospacedDigit()).foregroundStyle(Theme.Palette.ink2)
            Rectangle().fill(Theme.Palette.hairlineStrong).frame(width: 0.5, height: 18)
            Button(L10n.tr("Cancel"), action: onCancel)
                .buttonStyle(PillTextButton(color: Theme.Palette.ink, filled: true))
                .keyboardShortcut(.cancelAction)
            // No Return shortcut: a Return still on its way from the agent's
            // own typed line must never approve. Esc still cancels.
            Button(L10n.tr("Now")) { onApprove(Self.buttonSource()) }
                .buttonStyle(PillTextButton(color: Theme.Palette.accent, filled: false))
                .opacity(armed ? 1 : 0.4)
        }
        .padding(.leading, 6)
        .padding(.trailing, 6)
        .frame(height: 34)
        .floatingSurface(Capsule(), material: .regularMaterial)
        .overlay(Capsule().strokeBorder(Theme.Palette.hold.opacity(0.55), lineWidth: 1).allowsHitTesting(false))
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.tr("FlyingFree wants to @1 in @2 seconds", "\(summary.lowercased())", "\(secs)"))
        .accessibilityAction(named: L10n.tr("Cancel"), onCancel)
        .accessibilityAction(named: L10n.tr("Do it now")) { onApprove(.accessibility) }
    }

    /// A click, or a key on the focused button (full keyboard access).
    static func buttonSource() -> BuddyModel.ConfirmSource {
        switch (NSApp as NSApplication?)?.currentEvent?.type {
        case .keyDown?, .keyUp?: return .key
        default: return .click
        }
    }
}

struct PillTextButton: ButtonStyle {
    let color: Color
    let filled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Typography.label)
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .frame(height: 22)
            .background(Capsule().fill(filled ? Theme.Palette.ink.opacity(configuration.isPressed ? 0.14 : 0.07) : .clear))
            .contentShape(Capsule())
    }
}

/// Rounded bubble with a tail toward the buddy.
public struct BubbleShape: Shape {
    public var tailOnLeft: Bool
    public func path(in r: CGRect) -> Path {
        let tail: CGFloat = 8
        let rect = CGRect(x: tailOnLeft ? r.minX + tail : r.minX, y: r.minY, width: r.width - tail, height: r.height)
        var p = Path(roundedRect: rect, cornerRadius: min(Theme.Radius.bubble, rect.height / 2), style: .continuous)
        let cy = r.midY
        if tailOnLeft {
            p.move(to: CGPoint(x: rect.minX + 1, y: cy - 5))
            p.addQuadCurve(to: CGPoint(x: r.minX, y: cy), control: CGPoint(x: rect.minX - 2, y: cy - 1))
            p.addQuadCurve(to: CGPoint(x: rect.minX + 1, y: cy + 5), control: CGPoint(x: rect.minX - 2, y: cy + 1))
        } else {
            p.move(to: CGPoint(x: rect.maxX - 1, y: cy - 5))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: cy), control: CGPoint(x: rect.maxX + 2, y: cy - 1))
            p.addQuadCurve(to: CGPoint(x: rect.maxX - 1, y: cy + 5), control: CGPoint(x: rect.maxX + 2, y: cy + 1))
        }
        return p
    }
}

public struct SpeechBubble: View {
    public let bubble: BuddyModel.Bubble
    public let time: Double
    public let tailOnLeft: Bool

    public var body: some View {
        let shown = String(bubble.text.prefix(bubble.visible(at: time)))
        HStack(spacing: 1) {
            Text(shown)
                .font(Theme.Typography.bubble)
                .foregroundStyle(bubble.style == .transcript ? Theme.Palette.ink2 : Theme.Palette.ink)
            if bubble.style == .transcript {
                Rectangle().fill(Theme.Palette.canopy).frame(width: 1.5, height: 15)
                    .opacity(time.truncatingRemainder(dividingBy: 1) < 0.5 ? 1 : 0)
            }
        }
        .lineLimit(4)
        .frame(maxWidth: 240 - 24, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 9)
        .padding(.leading, 12 + (tailOnLeft ? 8 : 0))
        .padding(.trailing, 12 + (tailOnLeft ? 0 : 8))
        .floatingSurface(BubbleShape(tailOnLeft: tailOnLeft), material: .regularMaterial)
        .opacity(bubble.opacity(at: time))
        .offset(y: -4 * (1 - bubble.opacity(at: time)))
        .accessibilityHidden(true)
    }
}
