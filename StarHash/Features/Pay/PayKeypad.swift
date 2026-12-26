import StarHashKit
import SwiftUI

/// Pay's amount: the number alone, very large and bold, the digits rolling
/// as they change. Zero is drawn grey, so an empty amount reads as a
/// placeholder rather than a value. Rwanda has one currency, so it is not
/// drawn; VoiceOver reads it with the amount. Held, it offers Copy and
/// Paste in the system's menu, as Calculator's display does.
struct PayAmountDisplay: View {
    let amount: Int
    /// To four digits; onboarding's keypad has less room over it.
    var size: CGFloat = 112
    /// Bumped each time Pay is tapped with nothing typed: the amount shakes
    /// from side to side, as the reference's does.
    var shakes = 0
    /// Called with what Paste found on the pasteboard, for the keypad to
    /// read as an amount (or shake at).
    var onPaste: (String) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The shake's tap, played on its widest swing, and the wait for it.
    @State private var beats = 0
    @State private var beat: Task<Void, Never>?

    var body: some View {
        // A copy the keyframes' closure can take with it.
        let reduceMotion = reduceMotion
        Text(Money.format(amount))
            .font(.starhashNumber(size, weight: .bold, relativeTo: .largeTitle))
            .contentTransition(.numericText(value: Double(amount)))
            .foregroundStyle(amount == 0 ? Color.payPlaceholderText : Color.payPrimaryText)
            .lineLimit(1)
            // As big as the line allows: `size` to four digits, then down
            // to fit, so "10,000,000" at the largest text sizes still fits.
            .minimumScaleFactor(0.2)
            .padding(.horizontal, StarHashMetrics.screenPadding)
            .keyframeAnimator(initialValue: Shake(), trigger: shakes) { content, shake in
                // With Reduce Motion it dims and comes back instead.
                content
                    .offset(x: reduceMotion ? 0 : shake.x)
                    .opacity(reduceMotion ? 1 - shake.dim : 1)
            } keyframes: { _ in
                KeyframeTrack(\.x) {
                    for x in Shake.offsets {
                        CubicKeyframe(x, duration: 1.0 / 60)
                    }
                }
                KeyframeTrack(\.dim) {
                    CubicKeyframe(0.6, duration: 0.08)
                    CubicKeyframe(0, duration: 0.28)
                }
            }
            // The second beat of the heartbeat (Pay's press is the first):
            // a softer tap as the amount swings widest, so the two beats
            // span the shake. Another tap before it lands starts over.
            .sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.4), trigger: beats)
            .onChange(of: shakes) {
                beat?.cancel()
                beat = Task {
                    try? await Task.sleep(for: Shake.widestSwing)
                    if !Task.isCancelled { beats += 1 }
                }
            }
            .overlay {
                AmountEditMenu(amount: amount, onPaste: onPaste)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Money.formatWithCurrency(amount))
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityAction(named: "Copy") {
                guard amount > 0 else { return }
                UIPasteboard.general.string = String(amount)
            }
            .accessibilityAction(named: "Paste") {
                if let text = UIPasteboard.general.string { onPaste(text) }
            }
    }

    private struct Shake {
        var x: CGFloat = 0
        var dim: Double = 0

        /// Where the amount is, in points, every 60th of a second of the
        /// shake: measured frame by frame from the reference recording (the
        /// mean of its three shakes, at 3 pixels to the point). Three
        /// swings that widen, then a quick ring down, 0.37s in all.
        static let offsets: [CGFloat] = [
            0.87, 5.61, 11.45, 12.80, 3.12, -10.03, -15.85, -4.94, 10.90, 17.62, 9.69,
            0.16, -4.56, -3.85, -0.42, 0.86, 0.99, 0.16, -0.26, -0.32, -0.18, 0,
        ]

        /// When the shake reaches its widest swing, the third: frame n of
        /// `offsets` lands (n + 1) 60ths of a second in.
        static let widestSwing: Duration = {
            let frame = offsets.indices.max { abs(offsets[$0]) < abs(offsets[$1]) } ?? 0
            return .seconds(Double(frame + 1) / 60)
        }()
    }
}

/// Copy and Paste for the amount, in the system's edit menu over it: held,
/// the amount offers Copy (once there is one) and Paste (while there is
/// text to paste). Copy puts the plain number, "35000", where any amount
/// field takes it; Paste hands the text over as it is. The system's own
/// Paste, so pasting asks no permission.
private struct AmountEditMenu: UIViewRepresentable {
    let amount: Int
    let onPaste: (String) -> Void

    func makeUIView(context: Context) -> MenuView { MenuView() }

    func updateUIView(_ view: MenuView, context: Context) {
        view.amount = amount
        view.onPaste = onPaste
    }

    final class MenuView: UIView, UIEditMenuInteractionDelegate {
        var amount = 0
        var onPaste: (String) -> Void = { _ in }
        private var menu: UIEditMenuInteraction?

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            // The SwiftUI element above speaks for the amount.
            isAccessibilityElement = false
            let menu = UIEditMenuInteraction(delegate: self)
            addInteraction(menu)
            self.menu = menu
            addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held)))
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override var canBecomeFirstResponder: Bool { true }

        @objc private func held(_ press: UILongPressGestureRecognizer) {
            guard press.state == .began, amount > 0 || UIPasteboard.general.hasStrings else { return }
            becomeFirstResponder()
            TapHaptic.play(.medium)
            let point = CGPoint(x: bounds.midX, y: bounds.midY)
            menu?.presentEditMenu(with: UIEditMenuConfiguration(identifier: nil, sourcePoint: point))
        }

        /// Above the digits, clear of them, as over selected text (below
        /// them where there is no room above).
        func editMenuInteraction(_ interaction: UIEditMenuInteraction, targetRectFor configuration: UIEditMenuConfiguration) -> CGRect {
            bounds.insetBy(dx: 0, dy: bounds.height * 0.12)
        }

        override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
            switch action {
            case #selector(copy(_:)): amount > 0
            case #selector(paste(_:)): UIPasteboard.general.hasStrings
            default: false
            }
        }

        override func copy(_ sender: Any?) {
            UIPasteboard.general.string = String(amount)
        }

        override func paste(_ sender: Any?) {
            guard let text = UIPasteboard.general.string else { return }
            onPaste(text)
        }

        func editMenuInteraction(_ interaction: UIEditMenuInteraction, willDismissMenuFor configuration: UIEditMenuConfiguration, animator: any UIEditMenuInteractionAnimating) {
            animator.addCompletion { [weak self] in self?.resignFirstResponder() }
        }
    }
}

/// The 3 by 4 number pad under the wallet pill, across the full width: 1 to
/// 9, then Clear (a muted "." while there is nothing to clear), 0 and
/// delete ("<"). No keycaps, like a phone's dialler on a plain canvas.
///
/// A held key's digit dims, with nothing drawn around it; as it lifts the
/// digit flashes back in the accent (not with Reduce Motion).
struct PayKeypad: View {
    /// Called with every key; the caller applies it to its `AmountInput`
    /// and says whether anything changed.
    let onKey: (AmountInput.Key) -> Bool
    var canClear: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Bumped on every accepted key, so one light tap plays per press.
    @State private var accepted = 0
    /// Bumped when a key changes nothing (past the ceiling, delete at zero).
    @State private var refused = 0
    /// The key whose digit is still in the accent after its press.
    @State private var tintedKey: AmountInput.Key?

    private let rows: [[Int]] = [[1, 2, 3], [4, 5, 6], [7, 8, 9]]

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            ForEach(rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { digit in
                        key(.digit(digit)) {
                            Text(String(digit))
                                .font(.starhashNumber(26, weight: .semibold, relativeTo: .title2))
                        }
                        .accessibilityLabel(String(digit))
                    }
                }
            }
            GridRow {
                key(.clear) {
                    // A "." holds the place, as on a phone's keypad, until
                    // there is something to clear. Amounts are whole
                    // francs, so it is never a decimal point.
                    if canClear {
                        Text("Clear")
                            .starhashFont(17, weight: .medium, relativeTo: .body)
                    } else {
                        Text(".")
                            .font(.starhashNumber(30, weight: .semibold, relativeTo: .title2))
                            .foregroundStyle(Color.paySecondaryText)
                            // Up from the baseline to sit level with the digits.
                            .offset(y: -6)
                    }
                }
                .disabled(!canClear)
                .accessibilityLabel("Clear")
                .accessibilityHidden(!canClear)
                key(.digit(0)) {
                    Text("0")
                        .font(.starhashNumber(26, weight: .semibold, relativeTo: .title2))
                }
                .accessibilityLabel("0")
                key(.delete) {
                    Image(symbol: "chevron.left")
                        .font(.system(size: 22, weight: .semibold))
                }
                .accessibilityLabel("Delete")
                // Holding delete clears the lot, as on the system keypad.
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                    press(.clear)
                })
            }
        }
        .foregroundStyle(Color.payPrimaryText)
        .sensoryFeedback(.impact(weight: .light), trigger: accepted)
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.4), trigger: refused)
    }

    private func key(_ key: AmountInput.Key, @ViewBuilder label: () -> some View) -> some View {
        Button {
            press(key)
        } label: {
            label()
                // The flash is the accent a little faded, as in the reference.
                .foregroundStyle(tintedKey == key ? AnyShapeStyle(Color.payKeypadFlash.opacity(0.75)) : AnyShapeStyle(Color.payPrimaryText))
                // A digit too tall for a short key steps down rather than
                // pushing Pay's buttons under the tab bar.
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // 44, the smallest a tap target goes: on a short screen at
                // large text sizes the keys give up their height before
                // Balance and Pay can reach the tab bar.
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(KeypadKeyStyle())
    }

    private func press(_ key: AmountInput.Key) {
        if onKey(key) { accepted += 1 } else { refused += 1 }
        guard !reduceMotion else { return }
        // The digit flashes back in the accent, then to its own colour.
        tintedKey = key
        withAnimation(.easeOut(duration: 0.08).delay(0.04)) { tintedKey = nil }
    }
}

/// A held key: its digit dims, with no disc or bubble around it.
private struct KeypadKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.35 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}
