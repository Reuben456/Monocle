import SwiftUI
import AppKit

@MainActor
@Observable
final class UIState {
    var queueOpen = false
    /// The row being renamed, so Escape can cancel the edit before it is
    /// allowed to close the whole panel.
    var editingRow: UUID?
}

/// Reaches through SwiftUI to the real NSWindow, which is where the
/// chrome-less look, the floating level and mouse-moved events live.
struct WindowAccessor: NSViewRepresentable {
    var configure: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let v = NSView(frame: .zero)
        DispatchQueue.main.async { if let w = v.window { configure(w) } }
        return v
    }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { if let w = view.window { configure(w) } }
    }
}

struct RootView: View {
    @Bindable var store: Store
    @Bindable var ui: UIState

    @State private var trail = HazeTrail()
    @State private var haze = HazeState()
    @State private var pulling = false
    @State private var draft = ""
    @State private var nextHover = false
    @State private var keyMonitor: Any?
    @State private var mouseMonitor: Any?
    @FocusState private var entryFocused: Bool

    var body: some View {
        ZStack {
            ground

            stage
                .blur(radius: ui.queueOpen ? 9 : 0)
                .opacity(ui.queueOpen ? 0.28 : 1)
                .scaleEffect(ui.queueOpen ? 0.975 : 1)

            HazeView(trail: trail, state: haze)
                .ignoresSafeArea()

            if ui.queueOpen {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()
                    .onTapGesture { ui.queueOpen = false }
                    .transition(.opacity)

                QueueView(store: store, ui: ui)
                    .transition(.opacity.combined(with: .offset(y: 10)))
            }
        }
        .animation(.easeOut(duration: 0.3), value: ui.queueOpen)
        .overlay(alignment: .topTrailing) { chip }
        .background(WindowAccessor(configure: configure))
        .onAppear(perform: install)
        .onDisappear(perform: teardown)
        .onChange(of: store.floats) { _, float in
            NSApp.keyWindow?.level = float ? .floating : .normal
        }
    }

    // MARK: pieces

    private var ground: some View {
        ZStack {
            Ink.ground
            RadialGradient(colors: [Ink.ground2, Ink.ground.opacity(0)],
                           center: UnitPoint(x: 0.5, y: 0.06),
                           startRadius: 0, endRadius: 760)
        }
        .ignoresSafeArea()
    }

    private var chip: some View {
        Button(store.waiting == 0 ? "the queue" : "\(store.waiting) waiting") {
            ui.queueOpen.toggle()
        }
        .buttonStyle(ChipButton())
        .padding(.trailing, 20)
        .padding(.top, 15)
        .opacity(ui.queueOpen ? 0 : 1)
    }

    private var stage: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 8)

            LensView(store: store,
                     pulling: pulling,
                     entryFocused: $entryFocused,
                     draft: $draft)
                .frame(maxWidth: 470, maxHeight: 470)

            dial
            controls
            upNext

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 26)
        .padding(.top, 42)
        .padding(.bottom, 26)
    }

    private var dial: some View {
        HStack(spacing: 7) {
            ForEach(Array(store.tasks.prefix(9).enumerated()), id: \.element.id) { i, _ in
                Capsule()
                    .fill(i == 0 ? Ink.brass : Ink.inkFaint.opacity(0.32))
                    .frame(width: i == 0 ? 18 : 5, height: 5)
            }
            if store.tasks.count > 9 {
                Text("+\(store.tasks.count - 9)")
                    .font(Face.mono(9))
                    .foregroundStyle(Ink.inkFaint.opacity(0.6))
            }
        }
        .frame(height: 6)
        .animation(.easeOut(duration: 0.3), value: store.tasks.count)
    }

    @ViewBuilder
    private var controls: some View {
        HStack(spacing: 5) {
            if store.mode == .rest {
                Button(store.primaryVerb) { store.toggle() }
                    .buttonStyle(StageButton(accent: true))

                Button("Skip break") { advance { store.endBreak() } }
                    .buttonStyle(StageButton())

            } else if store.expired {
                Button("Break") { advance { store.startBreak() } }
                    .buttonStyle(StageButton(accent: true))

                Button("Done") { advance { store.markDone() } }
                    .buttonStyle(StageButton())

                Button("Again") { store.toggle() }
                    .buttonStyle(StageButton())

            } else {
                Button(store.primaryVerb) { store.toggle() }
                    .buttonStyle(StageButton(accent: true))
                    .disabled(store.tasks.isEmpty)

                Button("Done") { advance { store.markDone() } }
                    .buttonStyle(StageButton())
                    .disabled(store.tasks.isEmpty)

                Button("Later") { advance { store.later() } }
                    .buttonStyle(StageButton())
                    .disabled(store.tasks.count < 2)
            }
        }
    }

    @ViewBuilder
    private var upNext: some View {
        if let next = store.upNext {
            HStack(spacing: 11) {
                Text("then").engraved(8, tracking: 2.6).foregroundStyle(Ink.inkFaint)
                Text(next.text)
                    .font(Face.serif(13, .regular))
                    .foregroundStyle(Ink.inkSoft)
                    .lineLimit(1)
            }
            .frame(maxWidth: 420)
            .blur(radius: nextHover ? 0 : 2.6)
            .opacity(nextHover ? 0.85 : 0.42)
            .animation(.easeOut(duration: 0.3), value: nextHover)
            .onHover { nextHover = $0 }
        } else {
            Color.clear.frame(height: 18)
        }
    }

    // MARK: the focus pull

    private func advance(_ change: @escaping () -> Void) {
        withAnimation(.easeIn(duration: 0.2)) { pulling = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            change()
            withAnimation(.easeOut(duration: 0.28)) { pulling = false }
        }
    }

    // MARK: window + events

    private func configure(_ w: NSWindow) {
        w.acceptsMouseMovedEvents = true
        w.isMovableByWindowBackground = true
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.backgroundColor = .pair(0xDFE4E1, 0x070A09)
        w.level = store.floats ? .floating : .normal
        if w.frameAutosaveName.isEmpty { w.setFrameAutosaveName("MonocleMain") }
    }

    private func install() {
        store.applyAppearance()
        if store.tasks.isEmpty { entryFocused = true }

        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { e in
            if let content = e.window?.contentView {
                let p = content.convert(e.locationInWindow, from: nil)
                // AppKit measures from the bottom; the canvas from the top.
                trail.feed(CGPoint(x: p.x, y: content.bounds.height - p.y))
                if !haze.live { haze.live = true }
            }
            return e
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { e in handle(e) }
    }

    private func teardown() {
        [keyMonitor, mouseMonitor].compactMap { $0 }.forEach(NSEvent.removeMonitor)
        keyMonitor = nil
        mouseMonitor = nil
    }

    /// Bare-key shortcuts, which stay out of the way whenever you are typing.
    private func handle(_ e: NSEvent) -> NSEvent? {
        if e.keyCode == 53 {                       // escape
            if ui.editingRow != nil { ui.editingRow = nil; return nil }
            if ui.queueOpen { ui.queueOpen = false; return nil }
            return e
        }
        if e.window?.firstResponder is NSTextView { return e }
        if !e.modifierFlags.intersection([.command, .control, .option]).isEmpty { return e }

        switch e.keyCode {
        case 49:                                   // space
            store.toggle(); return nil
        case 36, 76:                               // return / enter
            advance { store.markDone() }; return nil
        default:
            break
        }

        switch e.charactersIgnoringModifiers?.lowercased() {
        case "s": advance { store.later() }; return nil
        case "b": advance { store.toggleBreak() }; return nil
        case "q": ui.queueOpen.toggle(); return nil
        case "a": ui.queueOpen = true; return nil
        case "r": store.resetClock(); return nil
        default:  return e
        }
    }
}
