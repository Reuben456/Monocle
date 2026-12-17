import SwiftUI

struct ChipButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Face.mono(10))
            .tracking(0.9)
            .foregroundStyle(Ink.inkSoft)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 4).strokeBorder(Ink.rule, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}

struct StageButton: ButtonStyle {
    var accent = false
    @State private var hover = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Face.mono(10))
            .textCase(.uppercase)
            .tracking(1.7)
            .foregroundStyle(accent ? Ink.brass : Ink.inkSoft)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(hover || accent ? Ink.rule : .clear, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.55 : 1)
            .onHover { hover = $0 }
    }
}

struct QuietButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Face.mono(10))
            .textCase(.uppercase)
            .tracking(1.6)
            .foregroundStyle(Ink.brass)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 4).strokeBorder(Ink.rule, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}

struct QueueView: View {
    @Bindable var store: Store
    @Bindable var ui: UIState

    @State private var draft = ""
    @State private var hovering: UUID?
    @State private var hoverRemove: UUID?
    @State private var editText = ""
    @FocusState private var addFocused: Bool
    @FocusState private var editFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            head
            addRow
            Divider().overlay(Ink.ruleSoft)
            body_list
            Divider().overlay(Ink.ruleSoft)
            foot
        }
        .frame(width: 470)
        .background(Ink.panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Ink.rule, lineWidth: 1))
        .shadow(color: .black.opacity(0.32), radius: 40, y: 16)
        .onAppear { addFocused = true }
    }

    private var head: some View {
        HStack {
            Text("The queue")
                .engraved(10, tracking: 3)
                .foregroundStyle(Ink.inkSoft)
            if !store.tasks.isEmpty {
                Text("\(store.tasks.count)")
                    .font(Face.mono(10))
                    .foregroundStyle(Ink.brass)
            }
            Spacer()
            Button("close  esc") { ui.queueOpen = false }
                .buttonStyle(.plain)
                .font(Face.mono(10))
                .foregroundStyle(Ink.inkFaint)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private var addRow: some View {
        HStack(spacing: 10) {
            TextField("", text: $draft, prompt:
                        Text("Add something for later").foregroundStyle(Ink.inkFaint))
                .textFieldStyle(.plain)
                .font(Face.serif(14, .regular))
                .foregroundStyle(Ink.ink)
                .focused($addFocused)
                .onSubmit(commit)
            Button("Add", action: commit)
                .buttonStyle(QuietButton())
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }

    private func commit() {
        store.add(draft)
        draft = ""
        addFocused = true
    }

    @ViewBuilder
    private var body_list: some View {
        if store.tasks.isEmpty {
            Text("Nothing waiting. That is the idea.")
                .font(Face.serif(14, .regular))
                .foregroundStyle(Ink.inkFaint)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 34)
        } else {
            List {
                ForEach(Array(store.tasks.enumerated()), id: \.element.id) { idx, item in
                    row(idx, item)
                        .listRowBackground(Color.clear)
                        .listRowSeparatorTint(Ink.ruleSoft)
                        .listRowInsets(EdgeInsets(top: 1, leading: 10, bottom: 1, trailing: 10))
                }
                .onMove { store.move(from: $0, to: $1) }
                .onDelete { offsets in
                    offsets.map { store.tasks[$0].id }.forEach(store.remove)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(height: min(CGFloat(store.tasks.count) * 40 + 10, 224))
        }
    }

    @ViewBuilder
    private func row(_ idx: Int, _ item: Store.Item) -> some View {
        let isCurrent = idx == 0
        let hot = hovering == item.id
        let isEditing = ui.editingRow == item.id

        HStack(spacing: 9) {
            // the row in the lens gets an anchor you can find at a glance
            Capsule()
                .fill(isCurrent ? Ink.brass : .clear)
                .frame(width: 2, height: 17)

            // reorder affordance: the rows have always been draggable, but
            // nothing said so
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(Ink.inkFaint)
                .opacity(hot && !isEditing ? 0.65 : 0)
                .frame(width: 11)

            Text(isCurrent ? "now" : String(format: "%02d", idx))
                .font(Face.mono(10))
                .foregroundStyle(isCurrent ? Ink.brass : Ink.inkFaint)
                .frame(width: 25, alignment: .leading)

            if isEditing {
                TextField("", text: $editText)
                    .textFieldStyle(.plain)
                    .font(Face.serif(14, .regular))
                    .foregroundStyle(Ink.ink)
                    .focused($editFocused)
                    .onSubmit { commitEdit(item) }
                    .padding(.vertical, 2)
                    .padding(.horizontal, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Ink.brass, lineWidth: 1)
                    )
            } else {
                Text(item.text)
                    .font(Face.serif(14, .regular))
                    .foregroundStyle(Ink.ink)
                    .lineLimit(2)
            }

            Spacer(minLength: 6)

            // a real target: 28x28 rather than the glyph's own ~10pt
            Button { store.remove(item.id) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle().fill(hoverRemove == item.id ? Ink.hoverHard : .clear)
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(hoverRemove == item.id ? Ink.ink
                             : Ink.inkFaint.opacity(hot ? 1 : 0.55))
            .onHover { hoverRemove = $0 ? item.id : nil }
            .help("Remove \"\(item.text)\"")
            .opacity(isEditing ? 0 : 1)
        }
        .padding(.vertical, 5)
        .padding(.trailing, 2)
        .padding(.leading, 6)
        .background(
            RoundedRectangle(cornerRadius: 5)
                .fill(hot && !isEditing ? Ink.hover : .clear)
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { beginEdit(item) }
        .onTapGesture { if idx > 0 && !isEditing { store.focus(item.id) } }
        .onHover { inside in
            if inside { hovering = item.id }
            else if hovering == item.id { hovering = nil }
        }
        .help(isCurrent ? "In the lens. Double-click to rename."
                        : "Click to move into the lens. Double-click to rename.")
        .contextMenu {
            if !isCurrent {
                Button("Move into the Lens") { store.focus(item.id) }
            }
            Button("Rename\u{2026}") { beginEdit(item) }
            Divider()
            Button("Remove") { store.remove(item.id) }
        }
    }

    private func beginEdit(_ item: Store.Item) {
        editText = item.text
        ui.editingRow = item.id
        DispatchQueue.main.async { editFocused = true }
    }

    private func commitEdit(_ item: Store.Item) {
        store.rename(item.id, to: editText)
        ui.editingRow = nil
    }

    private var foot: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Session").engraved(9, tracking: 2.2).foregroundStyle(Ink.inkFaint)
                Spacer()
                Picker("", selection: $store.durationMinutes) {
                    Text("10m").tag(10)
                    Text("25m").tag(25)
                    Text("45m").tag(45)
                    Text("90m").tag(90)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .tint(Ink.brass)
                .fixedSize()

                MinutesField(value: store.durationMinutes, range: 1...600) {
                    store.durationMinutes = $0
                }
            }

            HStack {
                Text("Break").engraved(9, tracking: 2.2).foregroundStyle(Ink.inkFaint)
                Spacer()
                Picker("", selection: $store.breakMinutes) {
                    Text("5m").tag(5)
                    Text("10m").tag(10)
                    Text("15m").tag(15)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .tint(Ink.brass)
                .fixedSize()

                MinutesField(value: store.breakMinutes, range: 1...120) {
                    store.breakMinutes = $0
                }
            }

            HStack {
                Text("Appearance").engraved(9, tracking: 2.2).foregroundStyle(Ink.inkFaint)
                Spacer()
                Picker("", selection: $store.appearance) {
                    Text("Auto").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .tint(Ink.brass)
                .fixedSize()

                Color.clear.frame(width: MinutesField.width, height: 1)
            }

            HStack(spacing: 20) {
                Toggle("Chime", isOn: Binding(get: { !store.muted },
                                              set: { store.muted = !$0 }))
                Toggle("Break follows focus", isOn: $store.autoBreak)
                Spacer()
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .tint(Ink.brass)
            .font(Face.mono(10))
            .foregroundStyle(Ink.inkSoft)

            HStack {
                Text("Finished today \u{2014} \(store.doneToday.count)")
                    .engraved(9, tracking: 2.2)
                    .foregroundStyle(Ink.inkFaint)
                Spacer()
                if !store.doneToday.isEmpty {
                    Button("clear") { store.clearFinished() }
                        .buttonStyle(.plain)
                        .font(Face.mono(9))
                        .foregroundStyle(Ink.inkFaint)
                        .help("Clear today's finished list")
                }
            }

            if !store.doneToday.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(store.doneToday.suffix(4).reversed())) { d in
                        Text(d.text)
                            .font(Face.serif(12.5, .regular))
                            .foregroundStyle(Ink.inkFaint)
                            .strikethrough(true, color: Ink.brass.opacity(0.8))
                            .lineLimit(1)
                    }
                }
            }

            Text("space  begin / pause    return  done    s  later    b  break    q  queue")
                .font(Face.mono(9))
                .foregroundStyle(Ink.inkFaint.opacity(0.8))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
    }
}

/// Types an exact number of minutes. The quick buttons stay; this is for
/// everything they do not cover. Out-of-range values clamp rather than refuse.
struct MinutesField: View {
    static let width: CGFloat = 70

    let value: Int
    let range: ClosedRange<Int>
    let commit: (Int) -> Void

    @State private var text = ""
    @FocusState private var editing: Bool

    var body: some View {
        HStack(spacing: 5) {
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .font(Face.mono(11))
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .foregroundStyle(Ink.ink)
                .frame(width: 32)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(editing ? Ink.brass : Ink.rule, lineWidth: 1)
                )
                .focused($editing)
                .onSubmit(apply)
                .onChange(of: editing) { _, nowEditing in
                    if !nowEditing { apply() }     // committing by clicking away
                }

            Text("min")
                .font(Face.mono(9))
                .foregroundStyle(Ink.inkFaint)
        }
        .frame(width: Self.width, alignment: .trailing)
        .onAppear { text = String(value) }
        .onChange(of: value) { _, v in
            if !editing { text = String(v) }       // a quick button was used
        }
    }

    private func apply() {
        guard let typed = Int(text.trimmingCharacters(in: .whitespaces)) else {
            text = String(value)
            return
        }
        let clamped = min(max(typed, range.lowerBound), range.upperBound)
        commit(clamped)
        text = String(clamped)
    }
}
