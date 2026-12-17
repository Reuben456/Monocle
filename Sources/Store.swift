import SwiftUI
import AppKit
import Observation

@MainActor
@Observable
final class Store {

    struct Item: Codable, Identifiable, Equatable, Hashable {
        var id = UUID()
        var text: String
    }

    struct Finished: Codable, Identifiable, Hashable {
        var id = UUID()
        var text: String
        var at: Date
    }

    // MARK: stored

    var tasks: [Item] = []
    var log: [Finished] = []
    enum Mode: String { case focus, rest }

    /// Deliberately not persisted: quitting mid-break and relaunching into one
    /// would be surprising. Every launch starts on the work.
    var mode: Mode = .focus

    var durationMinutes: Int = 25 {
        didSet { guard ready else { return }; if mode == .focus { resetClock() }; save() }
    }
    var breakMinutes: Int = 5 {
        didSet { guard ready else { return }; if mode == .rest { resetClock() }; save() }
    }
    var autoBreak = false { didSet { guard ready else { return }; save() } }
    var muted = false  { didSet { guard ready else { return }; save() } }
    var appearance = "system" { didSet { guard ready else { return }; applyAppearance(); save() } }
    var floats = false { didSet { guard ready else { return }; save() } }

    @ObservationIgnored private var ready = false

    // MARK: clock

    private(set) var running = false
    private(set) var expired = false
    private(set) var remaining: TimeInterval = 25 * 60
    @ObservationIgnored private var endsAt: Date?
    @ObservationIgnored private var ticker: Timer?

    // MARK: derived

    var current: Item? { tasks.first }
    var upNext: Item?  { tasks.count > 1 ? tasks[1] : nil }
    var waiting: Int   { max(0, tasks.count - 1) }
    var minutes: Int { mode == .focus ? durationMinutes : breakMinutes }
    var duration: TimeInterval { TimeInterval(minutes * 60) }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, 1 - remaining / duration))
    }

    var clock: String {
        if expired { return "time" }
        let s = max(0, Int(remaining.rounded(.up)))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    var phase: String {
        if mode == .rest { return "Break" }
        if tasks.isEmpty { return "Begin" }
        if expired { return "Time" }
        return running ? "In focus" : "Now"
    }

    var primaryVerb: String {
        if expired { return "Again" }
        if running { return "Pause" }
        return remaining < duration ? "Resume" : "Begin"
    }

    var doneToday: [Finished] {
        let cal = Calendar.current
        return log.filter { cal.isDateInToday($0.at) }
    }

    /// Compact enough to sit in the menu bar without crowding it.
    var menuTitle: String {
        if running || expired || mode == .rest { return clock }
        guard let t = current?.text else { return "Monocle" }
        return t.count > 16 ? String(t.prefix(15)) + "\u{2026}" : t
    }

    // MARK: lifecycle

    init() {
        if let data = try? Data(contentsOf: Self.fileURL),
           let snap = try? JSONDecoder().decode(Snapshot.self, from: data) {
            // Assigned inside init, so the didSet observers stay quiet.
            tasks = snap.tasks
            log = snap.log.suffix(120)
            durationMinutes = snap.durationMinutes
            muted = snap.muted
            floats = snap.floats
            appearance = snap.appearance ?? "system"
            breakMinutes = snap.breakMinutes ?? 5
            autoBreak = snap.autoBreak ?? false
        }
        remaining = duration
        ready = true
    }

    /// System, or pinned to one of the two. Mac apps are expected to offer this.
    func applyAppearance() {
        guard NSApp != nil else { return }      // may run before the app exists
        switch appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark":  NSApp.appearance = NSAppearance(named: .darkAqua)
        default:      NSApp.appearance = nil
        }
    }

    // MARK: queue

    func add(_ raw: String, toFront: Bool = false) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let item = Item(text: text)
        if toFront { tasks.insert(item, at: 0) } else { tasks.append(item) }
        save()
    }

    func markDone() {
        guard let t = current else { return }
        log.append(Finished(text: t.text, at: Date()))
        tasks.removeFirst()
        if mode == .focus { resetClock() }
        save()
    }

    func later() {
        guard tasks.count > 1 else { return }
        tasks.append(tasks.removeFirst())
        if mode == .focus { resetClock() }
        save()
    }

    func focus(_ id: UUID) {
        guard let i = tasks.firstIndex(where: { $0.id == id }), i > 0 else { return }
        tasks.insert(tasks.remove(at: i), at: 0)
        if mode == .focus { resetClock() }
        save()
    }

    func remove(_ id: UUID) {
        let wasCurrent = current?.id == id
        tasks.removeAll { $0.id == id }
        if wasCurrent && mode == .focus { resetClock() }
        save()
    }

    func move(from offsets: IndexSet, to destination: Int) {
        let wasFirst = tasks.first?.id
        tasks.move(fromOffsets: offsets, toOffset: destination)
        // Shuffling the backlog must not disturb a session already under way;
        // only a change to what is in the lens resets the clock.
        if mode == .focus, tasks.first?.id != wasFirst { resetClock() }
        save()
    }

    func rename(_ id: UUID, to raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty,
              let i = tasks.firstIndex(where: { $0.id == id }),
              tasks[i].text != text else { return }
        tasks[i].text = text
        save()
    }

    func clearFinished() {
        log.removeAll { Calendar.current.isDateInToday($0.at) }
        save()
    }

    // MARK: breaks

    func startBreak() {
        mode = .rest
        resetClock()
        begin()
    }

    /// Ends a break early and hands you back the work.
    func endBreak() {
        mode = .focus
        resetClock()
    }

    func toggleBreak() { mode == .rest ? endBreak() : startBreak() }

    // MARK: clock control

    func toggle() { running ? pause() : begin() }

    func begin() {
        guard current != nil else { return }
        if expired { resetClock() }
        running = true
        endsAt = Date().addingTimeInterval(remaining)
        ticker?.invalidate()
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        // .common keeps the clock honest while menus track or the window resizes.
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    func pause() {
        guard running, let e = endsAt else { return }
        remaining = max(0, e.timeIntervalSinceNow)
        running = false
        stopTicker()
    }

    func resetClock() {
        running = false
        expired = false
        remaining = duration
        endsAt = nil
        stopTicker()
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    private func tick() {
        guard running, let e = endsAt else { return }
        remaining = max(0, e.timeIntervalSinceNow)
        if remaining <= 0 { expire() }
    }

    private func expire() {
        running = false
        expired = true
        remaining = 0
        stopTicker()
        if !muted { NSSound(named: "Glass")?.play() }
        NSApp.requestUserAttention(.informationalRequest)

        if mode == .rest {
            // A finished break hands the work back, ready but not started.
            mode = .focus
            resetClock()
        } else if autoBreak {
            startBreak()
        }
    }

    // MARK: persistence

    private struct Snapshot: Codable {
        var tasks: [Item]
        var log: [Finished]
        var durationMinutes: Int
        var muted: Bool
        var floats: Bool
        var appearance: String?      // optional, so older state files still decode
        var breakMinutes: Int?
        var autoBreak: Bool?
    }

    private static var fileURL: URL {
        let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Monocle", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("state.json")
    }

    private func save() {
        let snap = Snapshot(tasks: tasks,
                            log: Array(log.suffix(120)),
                            durationMinutes: durationMinutes,
                            muted: muted,
                            floats: floats,
                            appearance: appearance,
                            breakMinutes: breakMinutes,
                            autoBreak: autoBreak)
        guard let data = try? JSONEncoder().encode(snap) else { return }
        try? data.write(to: Self.fileURL, options: .atomic)
    }
}
