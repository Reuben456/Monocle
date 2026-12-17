import SwiftUI

struct LensView: View {
    @Environment(\.colorScheme) private var scheme
    var store: Store
    var pulling: Bool
    @FocusState.Binding var entryFocused: Bool
    @Binding var draft: String

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)

            ZStack {
                glass(d)
                sheen(d)
                bezel(d)
                contents(d)
            }
            .frame(width: d, height: d)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: the glass

    private func glass(_ d: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [Ink.fieldHi, Ink.field, Ink.fieldEdge],
                                 center: UnitPoint(x: 0.46, y: 0.34),
                                 startRadius: 0,
                                 endRadius: d * 0.58))
            .shadow(color: Ink.lensShadow, radius: d * 0.085, x: 0, y: d * 0.018)
    }

    private func sheen(_ d: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [Color.white.opacity(scheme == .dark ? 0.05 : 0.24), .clear],
                                 center: UnitPoint(x: 0.32, y: 0.20),
                                 startRadius: 0,
                                 endRadius: d * 0.40))
    }

    // MARK: the bezel, which is also the clock

    private func bezel(_ d: CGFloat) -> some View {
        ZStack {
            Circle()
                .strokeBorder(Ink.brass.opacity(0.42), lineWidth: max(0.75, d * 0.0022))

            Circle()
                .stroke(Ink.ink.opacity(0.10), lineWidth: max(1, d * 0.0055))
                .padding(d * 0.028)

            Circle()
                .trim(from: 0, to: store.progress)
                .stroke(store.mode == .rest ? Ink.glass : Ink.brass,
                        style: StrokeStyle(lineWidth: max(1.5, d * 0.008), lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(d * 0.028)
                .animation(.linear(duration: 0.28), value: store.progress)

            // where the session starts, and where it ends
            Rectangle()
                .fill(Ink.brass.opacity(0.55))
                .frame(width: max(1, d * 0.004), height: d * 0.024)
                .offset(y: -d / 2 + d * 0.012)
        }
    }

    // MARK: what you are meant to read

    @ViewBuilder
    private func contents(_ d: CGFloat) -> some View {
        VStack(spacing: d * 0.042) {
            Text(store.phase)
                .engraved(max(8, d * 0.021), tracking: d * 0.009)
                .foregroundStyle(eyebrow)

            if store.mode == .rest {
                // An optical instrument asking you to change focal distance.
                Text(Self.restLine)
                    .font(Face.serif(Self.taskSize(d, Self.restLine.count)))
                    .foregroundStyle(Ink.ink)
                    .multilineTextAlignment(.center)
                    .lineSpacing(d * 0.004)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let task = store.current {
                Text(task.text)
                    .font(Face.serif(Self.taskSize(d, task.text.count)))
                    .foregroundStyle(Ink.ink)
                    .multilineTextAlignment(.center)
                    .lineSpacing(d * 0.004)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                TextField("", text: $draft, prompt:
                            Text("What is the one thing?").foregroundStyle(Ink.inkFaint))
                    .textFieldStyle(.plain)
                    .font(Face.serif(d * 0.070))
                    .foregroundStyle(Ink.ink)
                    .multilineTextAlignment(.center)
                    .focused($entryFocused)
                    .onSubmit {
                        store.add(draft)
                        draft = ""
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(entryFocused ? Ink.brass : Ink.rule)
                            .frame(height: 1)
                            .offset(y: d * 0.028)
                    }
            }

            Text(store.tasks.isEmpty && store.mode == .focus ? "press return" : store.clock)
                .font(Face.mono(max(9, d * 0.030)))
                .tracking(d * 0.006)
                .monospacedDigit()
                .foregroundStyle(readout)
                .contentTransition(.numericText())
        }
        .frame(width: d * 0.70)
        .blur(radius: pulling ? 12 : 0)
        .opacity(pulling ? 0 : 1)
        .scaleEffect(pulling ? 1.04 : 1)
    }

    static let restLine = "Look at something far away."

    private var eyebrow: Color {
        if store.expired { return Ink.brass }
        return store.mode == .rest ? Ink.glass : Ink.inkFaint
    }

    private var readout: Color {
        if store.expired { return Ink.brass }
        if store.mode == .rest { return Ink.glass }
        return store.running ? Ink.glass : Ink.inkFaint
    }

    /// Longer thoughts get smaller type, so the lens never overflows.
    static func taskSize(_ d: CGFloat, _ n: Int) -> CGFloat {
        switch n {
        case ..<17: return d * 0.130
        case ..<39: return d * 0.098
        case ..<85: return d * 0.072
        default:    return d * 0.055
        }
    }
}

extension Ink {
    /// A cast shadow in light, a gathered glow in dark - the same declaration.
    static let lensShadow = Color(nsColor: .pair(0x122018, 0xCBA162, alpha: 0.19))
}
