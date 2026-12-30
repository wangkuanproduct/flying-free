import ZhidianCore
import ZhidianClient
import SwiftUI

/// History: tasks by day, each action with its six clocks
/// (See, Send, Think, Act, App, Check). 900 x 560.
struct HistoryView: View {
    @ObservedObject var state: AppState
    @ViewState var selection: String?
    @ViewState var query = ""

    var filtered: [TaskRecord] {
        Self.filter(state.tasks, matching: query)
    }

    private static func searchTerm(_ query: String) -> String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func filter(_ tasks: [TaskRecord], matching query: String) -> [TaskRecord] {
        let term = searchTerm(query)
        return term.isEmpty ? tasks : tasks.filter { $0.title.localizedCaseInsensitiveContains(term) || L10n.sample($0.title).localizedCaseInsensitiveContains(term) }
    }

    var groups: [(String, [TaskRecord])] {
        let cal = Calendar.current
        var today: [TaskRecord] = [], yesterday: [TaskRecord] = [], earlier: [TaskRecord] = []
        for t in filtered {
            if cal.isDateInToday(t.started) { today.append(t) } else if cal.isDateInYesterday(t.started) { yesterday.append(t) } else { earlier.append(t) }
        }
        return [(L10n.tr("Today"), today), (L10n.tr("Yesterday"), yesterday), (L10n.tr("Earlier"), earlier)].filter { !$0.1.isEmpty }
    }

    static func detailTask(from tasks: [TaskRecord], matching query: String, selection: String?) -> TaskRecord? {
        let visible = filter(tasks, matching: query)
        return visible.first { $0.id == selection } ?? visible.first { $0.state != "active" } ?? visible.first
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(groups, id: \.0) { g in
                    Section(g.0) {
                        ForEach(g.1) { t in row(t).tag(t.id) }
                    }
                }
            }
            .searchable(text: $query, placement: .sidebar, prompt: L10n.tr("Search tasks"))
            .navigationSplitViewColumnWidth(280)
        } detail: {
            if let t = Self.detailTask(from: state.tasks, matching: query, selection: selection) {
                detail(t)
            } else {
                ContentUnavailableView(Self.searchTerm(query).isEmpty ? L10n.tr("No tasks yet") : L10n.tr("No tasks match your search"),
                    systemImage: Self.searchTerm(query).isEmpty ? "clock.arrow.circlepath" : "magnifyingglass")
            }
        }
        .tint(P.canopy)
        .frame(width: 900, height: 560)
        .onAppear {
            if selection == nil { selection = Self.detailTask(from: state.tasks, matching: query, selection: nil)?.id }
        }
    }

    func row(_ t: TaskRecord) -> some View {
        HStack(spacing: 8) {
            StepGlyph(status: t.historyStatus.glyph)
            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.sample(t.title)).font(T.body).lineLimit(2).help(L10n.sample(t.title))
                Text(t.started.formatted(date: .omitted, time: .shortened)).font(T.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(formatDuration(t.duration)).font(T.mono.monospacedDigit()).foregroundStyle(.secondary)
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
        .accessibilityValue(t.historyStatus.label)
    }

    func detail(_ t: TaskRecord) -> some View {
        let scale = max(1, t.steps.map(\.totalMs).max() ?? 1)
        let waited = t.steps.compactMap(\.waitedMs).reduce(0, +)
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(L10n.sample(t.title)).font(.system(size: 21, weight: .semibold)).foregroundStyle(P.ink)
                        Spacer()
                        HStack(spacing: 5) {
                            StepGlyph(status: t.historyStatus.glyph)
                            Text(t.historyStatus.label).font(T.label).foregroundStyle(P.ink2)
                        }.fixedSize()
                    }
                    Text(meta(t, waited: waited)).font(T.callout).foregroundStyle(P.ink2)
                }
                if !t.notes.isEmpty {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "text.bubble").foregroundStyle(P.accent)
                        Text(t.notes.map { L10n.message($0) }.joined(separator: " ")).font(T.body).foregroundStyle(P.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }.padding(14)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.card).fill(P.surfaceSunken))
                }
                if !t.steps.isEmpty {
                    Label(L10n.tr("Execution timeline"), systemImage: "chart.bar.xaxis")
                        .font(T.headline).foregroundStyle(P.ink).padding(.top, 8)
                    legend
                }
                VStack(spacing: 0) {
                    ForEach(Array(t.steps.enumerated()), id: \.1.id) { i, s in
                        actionRow(i + 1, s, scale: scale)
                        if i < t.steps.count - 1 { Divider().overlay(P.hairline) }
                    }
                }
                HStack(spacing: 8) {
                    Button(L10n.tr("Replay in Dry-run")) {
                        state.chooseMode(.dryRun)
                        state.ask(t.title, replay: true)  // never remembered: the title may be model text
                    }.buttonStyle(PrimaryButton()).opacity(t.titleIsRedacted ? 0.5 : 1)
                        // A typing request saved as its length: nothing to replay.
                        .disabled(t.titleIsRedacted)
                    Button(L10n.tr("Copy log")) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(Self.copyLog(t), forType: .string)
                    }.buttonStyle(SecondaryButton())
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(P.surface)
    }

    /// What Copy log puts on the clipboard: one line per step and its time,
    /// with the client's reason after a failed one (public #1297), as
    /// history.json keeps them: a typed value only as its length
    /// (`type [typed 12 chars]`), also where a `done` or `say` line quotes
    /// it. Copied text is meant to be pasted into an issue or a chat, so it
    /// never carries what the task typed (public #2595).
    static func copyLog(_ t: TaskRecord) -> String {
        Step.copyLog(t.persisted.steps)
    }

    func meta(_ t: TaskRecord, waited: Double) -> String {
        let cal = Calendar.current
        let day = cal.isDateInToday(t.started) ? L10n.tr("Today") : cal.isDateInYesterday(t.started) ? L10n.tr("Yesterday")
            : t.started.formatted(.dateTime.day().month(.abbreviated))
        var s = L10n.tr("@1 @2 · @3 · @4 actions · @5", "\(day)", "\(t.started.formatted(date: .omitted, time: .shortened))", "\(L10n.tr(t.mode.capitalized))", "\(t.steps.count)", "\(String(format: L10n.tr("%.1f s"), t.duration))")
        if waited > 0 { s += String(format: L10n.tr(", %.1f s of it waiting for you"), waited / 1000) }
        return s
    }

    static let clockNames = [L10n.tr("See"), L10n.tr("Send"), L10n.tr("Think"), L10n.tr("Act"), L10n.tr("App"), L10n.tr("Check")]
    static let clockColors: [Color] = [P.ink3, P.sky, P.canopy, P.hold, P.canopyHi, P.landed]

    var legend: some View {
        HStack(spacing: 12) {
            ForEach(0..<6) { i in
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(Self.clockColors[i]).frame(width: 8, height: 8)
                    Text(Self.clockNames[i]).font(T.caption).foregroundStyle(P.ink2)
                }
            }
            HStack(spacing: 4) {
                Hatch().frame(width: 8, height: 8).clipShape(RoundedRectangle(cornerRadius: 2))
                Text(L10n.tr("Waited for you")).font(T.caption).foregroundStyle(P.ink2)
            }
        }
        .accessibilityHidden(true)
    }

    func actionRow(_ n: Int, _ s: Step, scale: Double) -> some View {
        let values = [s.see, s.send, s.think, s.act, s.app, s.check].map { $0 ?? 0 }
        let width: Double = 198
        return HStack(spacing: 10) {
            Text("\(n)").font(T.monoStrong).foregroundStyle(P.accent).frame(width: 22, height: 22).background(P.canopySoft, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.command(s.line)).font(T.label).foregroundStyle(P.ink).lineLimit(2).help(L10n.command(s.line))
                Text(L10n.step(s.text)).font(T.caption).foregroundStyle(s.ok ? P.ink3 : P.cutaway).lineLimit(1)
                    .help(s.error ?? s.text)  // the client's whole reason for a failed step
            }
            .frame(width: 170, alignment: .leading)
            Image(systemName: s.ok ? "checkmark" : "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(s.ok ? P.landed : P.cutaway)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 1) {
                    ForEach(0..<6) { i in
                        let w = max(0, values[i] / scale * width)
                        if w > 0 {
                            if i == 3, let waited = s.waitedMs, waited > 0 {
                                let ww = min(w, waited / scale * width)
                                HStack(spacing: 0) {
                                    RoundedRectangle(cornerRadius: 2).fill(Self.clockColors[3]).frame(width: max(1, w - ww))
                                    Hatch().frame(width: ww).clipShape(RoundedRectangle(cornerRadius: 2))
                                }
                            } else {
                                RoundedRectangle(cornerRadius: 2).fill(Self.clockColors[i]).frame(width: max(1.5, w))
                            }
                        }
                    }
                }
                .frame(width: width, height: 8, alignment: .leading)
                .background(P.surfaceSunken).clipShape(Capsule())
                if let waited = s.waitedMs, waited > 0 {
                    Text(String(format: L10n.tr("waited %.1f s for you"), waited / 1000)).font(T.caption).foregroundStyle(P.holdInk)
                }
            }
            .help(zip(Self.clockNames, values).map { L10n.tr("@1 @2 ms", "\($0)", "\(Int($1))") }.joined(separator: "  "))
            Spacer()
            Text(String(format: L10n.tr("%.2f s"), s.totalMs / 1000)).font(T.monoStrong.monospacedDigit()).foregroundStyle(P.ink)
                .fixedSize().frame(width: 58, alignment: .trailing)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tr("Action @1, @2, @3 seconds: think @4 milliseconds, act @5", "\(n)", "\(L10n.step(s.text))", "\(String(format: "%.1f", s.totalMs / 1000))", "\(Int(s.think ?? 0))", "\(Int(s.act ?? 0))"))
    }
}

/// Amber diagonal stripes for time spent waiting on a confirmation.
struct Hatch: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(P.hold.opacity(0.25)))
            var x: CGFloat = -size.height
            while x < size.width {
                var p = Path()
                p.move(to: CGPoint(x: x, y: size.height))
                p.addLine(to: CGPoint(x: x + size.height, y: 0))
                ctx.stroke(p, with: .color(P.hold), lineWidth: 1.6)
                x += 4
            }
        }
    }
}
