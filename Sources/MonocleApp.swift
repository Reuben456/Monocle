import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    // Closing the window parks the app in the menu bar rather than quitting it.
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { app.windows.first?.makeKeyAndOrderFront(nil) }
        return true
    }
}

@main
struct MonocleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var store = Store()
    @State private var ui = UIState()

    var body: some Scene {
        Window("Monocle", id: "main") {
            RootView(store: store, ui: ui)
                .frame(minWidth: 440, minHeight: 480)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 780, height: 640)
        .commands { menus }

        MenuBarExtra {
            MenuContent(store: store)
        } label: {
            Text(store.menuTitle).font(.system(size: 12, design: .monospaced))
        }
    }

    @CommandsBuilder
    private var menus: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Add Task\u{2026}") { ui.queueOpen = true }
                .keyboardShortcut("n")
        }

        CommandMenu("Session") {
            Button(store.primaryVerb) { store.toggle() }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(store.tasks.isEmpty)

            Button("Done") { store.markDone() }
                .keyboardShortcut("d")
                .disabled(store.tasks.isEmpty)

            Button("Later") { store.later() }
                .keyboardShortcut("l")
                .disabled(store.tasks.count < 2)

            Button(store.mode == .rest ? "Skip Break" : "Take a Break") { store.toggleBreak() }
                .keyboardShortcut("b")
                .disabled(store.tasks.isEmpty)

            Divider()

            Button("Reset Clock") { store.resetClock() }
                .keyboardShortcut("r", modifiers: [.command, .shift])

            Picker("Session Length", selection: $store.durationMinutes) {
                Text("10 minutes").tag(10)
                Text("25 minutes").tag(25)
                Text("45 minutes").tag(45)
                Text("90 minutes").tag(90)
            }

            Toggle("Start Breaks Automatically", isOn: $store.autoBreak)

            Toggle("Chime", isOn: Binding(get: { !store.muted }, set: { store.muted = !$0 }))
        }

        CommandGroup(after: .toolbar) {
            Button("Show Queue") { ui.queueOpen.toggle() }
                .keyboardShortcut("k")
            Toggle("Float on Top", isOn: $store.floats)
                .keyboardShortcut("t", modifiers: [.command, .shift])
        }
    }
}

struct MenuContent: View {
    @Bindable var store: Store
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if let current = store.current {
            Text(current.text)
            Divider()
            Button(store.primaryVerb) { store.toggle() }
            Button("Done") { store.markDone() }
            Button("Later") { store.later() }.disabled(store.tasks.count < 2)
            Button(store.mode == .rest ? "Skip Break" : "Take a Break") { store.toggleBreak() }
        } else {
            Text("Nothing in the lens")
        }

        Divider()

        Button("Open Monocle") {
            NSApp.activate(ignoringOtherApps: true)
            openWindow(id: "main")
        }
        Button("Quit Monocle") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
