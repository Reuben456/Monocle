import SwiftUI
import AppKit

/// The trail of light the pointer leaves behind. Kept deliberately outside the
/// observation system: TimelineView already drives the redraw, so publishing
/// every puff would invalidate the view tree sixty times a second for nothing.
final class HazeTrail {
    struct Puff {
        var p: CGPoint
        var life: Double
        var v: Double
    }

    private(set) var puffs: [Puff] = []
    private var last: CGPoint?
    private var lastTick = Date()
    private let lifetime: Double = 0.95
    private let cap = 44

    var isEmpty: Bool { puffs.isEmpty }

    func feed(_ point: CGPoint) {
        defer { last = point }
        guard let l = last else { return }
        let dx = point.x - l.x, dy = point.y - l.y
        let d = sqrt(dx * dx + dy * dy)
        guard d > 1.2 else { return }

        let v = min(1, 0.32 + Double(d) / 46)
        let steps = min(5, max(1, Int(ceil(d / 28))))   // fill the gaps on fast moves
        for i in 1...steps {
            let f = CGFloat(i) / CGFloat(steps)
            puffs.append(Puff(p: CGPoint(x: l.x + dx * f, y: l.y + dy * f), life: 1, v: v))
        }
        if puffs.count > cap { puffs.removeFirst(puffs.count - cap) }
    }

    func forget() { last = nil }

    /// Decay by elapsed time, so the haze fades identically at 60Hz and 120Hz.
    func step(now: Date) {
        let dt = min(0.1, max(0, now.timeIntervalSince(lastTick)))
        lastTick = now
        guard !puffs.isEmpty else { return }
        let drop = dt / lifetime
        for i in puffs.indices { puffs[i].life -= drop }
        puffs.removeAll { $0.life <= 0 }
    }
}

@MainActor
@Observable
final class HazeState {
    var live = false
}

struct HazeView: View {
    @Environment(\.colorScheme) private var scheme
    let trail: HazeTrail
    let state: HazeState

    @State private var sprite: NSImage?
    private let radius: CGFloat = 172

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !state.live)) { tl in
            Canvas { g, _ in
                trail.step(now: tl.date)

                guard !trail.isEmpty, let sprite else {
                    if state.live { Task { @MainActor in state.live = false } }
                    return
                }

                let resolved = g.resolve(Image(nsImage: sprite))
                let strength = Ink.hazeStrength(scheme)
                g.blendMode = .plusLighter

                for puff in trail.puffs {
                    let a = pow(puff.life, 1.8) * strength * puff.v
                    if a < 0.005 { continue }
                    let r = radius * (0.5 + (1 - puff.life) * 1.1)   // spreads as it fades
                    g.opacity = a
                    g.draw(resolved, in: CGRect(x: puff.p.x - r, y: puff.p.y - r,
                                                width: r * 2, height: r * 2))
                }
            }
        }
        .allowsHitTesting(false)
        .blendMode(.plusLighter)
        .task(id: scheme) { sprite = Self.makeSprite(radius: radius, scheme: scheme) }
    }

    /// One soft puff, rendered once per appearance and then stamped along the path.
    private static func makeSprite(radius r: CGFloat, scheme: ColorScheme) -> NSImage {
        let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        var tint = NSColor.white
        if let appearance {
            appearance.performAsCurrentDrawingAppearance {
                tint = Ink.hazeColor.usingColorSpace(.sRGB) ?? .white
            }
        }

        return NSImage(size: NSSize(width: r * 2, height: r * 2), flipped: false) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            let stops: [(CGFloat, CGFloat)] = [(0, 0.40), (0.28, 0.17), (0.62, 0.05), (1, 0)]
            let colors = stops.map { tint.withAlphaComponent($0.1).cgColor } as CFArray
            guard let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: colors,
                                        locations: stops.map { $0.0 }) else { return false }
            let mid = CGPoint(x: r, y: r)
            c.drawRadialGradient(grad, startCenter: mid, startRadius: 0,
                                 endCenter: mid, endRadius: r, options: [])
            return true
        }
    }
}
