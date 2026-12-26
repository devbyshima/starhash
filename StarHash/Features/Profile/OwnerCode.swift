import StarHashKit
import SwiftUI

/// What is being typed beside the owner's code, which follows it.
struct CodeTyping: Equatable {
    enum Field { case name, number }

    /// What is in the number's field, nil until it is touched.
    var number: String?
    /// The field the keyboard is up for.
    var field: Field?

    /// Whether the number is part way to another one than `saved`, so the
    /// code on screen is not the one Share would send.
    func isBetweenNumbers(from saved: Recipient?) -> Bool {
        number.map { Recipient.ownNumber($0)?.destination != saved?.destination } ?? false
    }
}

/// The owner's QR code, made in front of them from what they enter. Before
/// there is anything it is three corners and a field of dots; at every digit
/// of the number and every letter of the name the tree on it grows or
/// shrinks and throws more of the code out, and with the number's last digit
/// it is whole and scans (`CodeTiles`). Until then it is no code at all
/// (`PaymentQR.draft`), so nobody can be paid through half a number. Whole,
/// it goes on following the name, the number and the photo's id.
///
/// The tree is theirs alone (`OwnerTree`). A tap stands it up, turning
/// (`QRTreeView`), and another lays it flat again. It waits under the
/// drawing, laid flat and the same to the eye, so one takes over from the
/// other unseen; the drawing is what shows while the keyboard is up.
struct OwnerCodeView: View {
    let typing: CodeTyping

    @Environment(Owner.self) private var owner
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var tiles = CodeTiles()
    /// Goes up as the code comes whole, for its haptic.
    @State private var timesMade = 0
    /// The code the tree is built for, once the typing pauses, and the one
    /// it has been drawn with.
    @State private var built: PaymentQR.Draft?
    @State private var drawn: PaymentQR.Draft?
    /// Stood up as the tree.
    @State private var isTree = false
    /// The tree was standing when the drawing last took over from it, so
    /// one fades into the other.
    @State private var fades = false
    /// The keyboard is up, or its room is still being given back.
    @State private var isResizing = false

    private var isTyping: Bool { typing.field != nil }

    private var draft: PaymentQR.Draft {
        PaymentQR.draft(
            number: typing.number, saved: owner.codeRecipient, name: owner.name,
            photoID: AppEnvironment.serverSync.sharedPhotoID
        )
    }

    var body: some View {
        let draft = draft
        let palette = QRPalette.of(colorScheme)
        let isCovered = (isTyping || isResizing) && !isTree
        let showsTiles = isCovered || !draft.isWhole || built != draft || drawn != draft
        ZStack {
            if let built {
                QRTreeView(text: built.text, tree: built.tree, showsCode: !isTree) { drawn = built }
                    // Its picture does not resize with the keyboard.
                    .animation(isCovered && fades ? .linear(duration: 0.01).delay(0.15) : nil) { $0.opacity(isCovered ? 0 : 1) }
            }
            // Always there, so it is never laid out in the middle of a move.
            Color.clear
                .overlay { CodeTilesView(tiles: tiles, palette: palette, isStill: reduceMotion) }
                .animation(showsTiles ? (fades || isTree ? .easeOut(duration: 0.15) : nil) : .easeOut(duration: 0.2)) {
                    $0.opacity(showsTiles ? 1 : 0)
                }
        }
        .aspectRatio(1, contentMode: .fit)
        // Moved and resized as one as the keyboard comes and goes.
        .geometryGroup()
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        .allowsHitTesting(draft.isWhole)
        .sensoryFeedback(.impact(weight: .medium), trigger: isTree)
        // A digit or a letter more or less, and the whole code landing.
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: draft)
        .sensoryFeedback(.success, trigger: timesMade)
        .onChange(of: draft, initial: true) { old, new in
            // What changes is seen on the code, laid flat.
            if old != new { layFlat() }
            follow(new, animated: old != new && !reduceMotion)
        }
        .task(id: isTyping) {
            if isTyping {
                isResizing = true
                layFlat()
            } else if isResizing {
                try? await Task.sleep(for: .seconds(0.5))
                if !Task.isCancelled { isResizing = false }
            }
        }
        .task(id: draft) {
            if let whole = tiles.comesWhole {
                await pause(until: whole)
                guard !Task.isCancelled else { return }
                timesMade += 1
            }
            // Not while it is still being made: the tree is a lot to build,
            // and is not wanted before then.
            await pause(until: tiles.settles + 0.05)
            guard !Task.isCancelled else { return }
            built = draft.isWhole ? draft : nil
        }
        .accessibilityElement()
        .accessibilityLabel(String(starhash: "Your StarHash QR code"))
        .accessibilityHint(isTree ? String(starhash: "Shows it as a QR code") : String(starhash: "Shows it as a tree"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, toggle)
        .accessibilityHidden(!draft.isWhole)
        #if DEBUG
        // -qrTree: the tree straight away; -qrTap <seconds>: a tap after
        // that long, to record the swing.
        .onAppear {
            if DebugLaunch.arguments.contains("-qrTree") { isTree = true }
        }
        .task {
            guard let delay = DebugLaunch.value(after: "-qrTap").flatMap(Double.init) else { return }
            try? await Task.sleep(for: .seconds(delay))
            toggle()
        }
        #endif
    }

    private func layFlat() {
        fades = isTree
        isTree = false
    }

    private func toggle() {
        // The keyboard goes with a tap, and leaves the tree its room.
        if isTyping { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
        isTree.toggle()
    }

    private func pause(until time: Double) async {
        let left = time - Date.now.timeIntervalSinceReferenceDate
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
    }

    private func follow(_ draft: PaymentQR.Draft, animated: Bool) {
        guard let modules = QRModules(text: draft.text) else { return }
        tiles.show(modules, tree: draft.tree, share: draft.share, animated: animated)
    }
}
