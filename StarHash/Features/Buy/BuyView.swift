import StarHashKit
import SwiftUI

/// Buy: the codes kept on hand to dial in a tap (`USSDShortcutList`), laid
/// out as Activity lists transactions, after Keaser's Home: one card of
/// rows split by the dashed line, each its symbol on a tile, its name and
/// what it does, and the code where a transaction shows its amount. The
/// call button dials and a tap opens the code's details; holding a row
/// offers Pin, Edit and Delete, a swipe from the right deletes it and one
/// from the left pins it (up to eight, as tiles at the top). It comes with MoMo's pending approvals and cash out,
/// the airport's parking and MTN's virtual card; the + at the top right adds one's own,
/// in Keaser's New Category sheet (`ShortcutEditor`). The menu a code opens
/// asks for the amount and the PIN, so nothing is logged in Activity.
struct BuyView: View {
    @Environment(USSDShortcutList.self) private var shortcuts
    @Environment(Dialler.self) private var dialler

    /// The sheet open: a new code, or one being edited.
    @State private var editing: ShortcutDraft?
    /// A code's details, opened by tapping its card.
    @State private var details: USSDShortcut?
    /// What the details sheet asked for, done once it has gone: the editor
    /// opens, or the code dials, only after the sheet is down.
    @State private var afterDetails: AfterDetails?
    /// The code the delete question is about, while it is asked.
    @State private var codeToDelete: USSDShortcut?
    @AppStorage(Preferences.confirmDeletes) private var confirmDeletes: Bool

    private enum AfterDetails {
        case edit(ShortcutDraft)
        case dial(String)
        case delete(USSDShortcut)
    }
    @State private var deletedCount = 0
    @State private var pinnedCount = 0
    /// Eight pinned already, when one more was asked for.
    @State private var pinsFull = false
    /// Arranging the pinned codes: they wiggle and follow a finger to a new
    /// place, as on the Home Screen, until Done.
    @State private var arranging = false
    /// The pinned code under the finger while arranging, where the finger
    /// is in the grid, and where on the tile it took hold. The point is in
    /// an observable of its own that only the lifted tile reads, so
    /// following the finger moves that tile alone: as this page's state,
    /// every frame of a drag ran the whole page again.
    @State private var dragID: USSDShortcut.ID?
    @State private var drag = PinnedDrag()
    @State private var grabOffset: CGSize = .zero
    @State private var gridWidth: CGFloat = 360
    /// The width of a code's row, for its long-press preview.
    @State private var codeWidth: CGFloat = 360
    /// True while a finger is down on a tile, arranging; false again when
    /// it lifts or the drag is cancelled, which settles the tile either way.
    @GestureState private var arrangeDragActive = false
    /// Bumped as a dragged tile passes another, for a tick each time.
    @State private var reorderTicks = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The header is a Soft Edge bar: the codes scroll under it.
        ZStack {
            if shortcuts.shortcuts.isEmpty {
                EmptyStateView(
                    doodle: .codes,
                    title: "No Codes"
                )
                .padding(.horizontal, StarHashMetrics.screenPadding)
                .starhashCentredOverTabBar()
                .transition(.opacity)
            } else {
                list
                    // The list scrolls clear of the tab bar; the empty state
                    // centres itself over it.
                    .starhashTabBarClearance()
                    .transition(.opacity)
            }
        }
        .starhashSoftEdgeHeader {
            PageHeader(page: .buy) { PageTitle(text: "Buy") } trailing: {
                // Done while arranging the pinned codes, + otherwise; the
                // glyph swaps in place.
                SwapGlassButton(symbol: arranging ? "checkmark" : "plus", label: arranging ? "Done" : "Add a code") {
                    if arranging {
                        withAnimation(.smooth(duration: 0.3)) { arranging = false }
                    } else {
                        editing = ShortcutDraft()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.starhashBackground.ignoresSafeArea())
        .animation(.smooth(duration: 0.3), value: shortcuts.shortcuts)
        .sensoryFeedback(.impact(flexibility: .rigid), trigger: deletedCount)
        .sensoryFeedback(.impact(weight: .medium), trigger: pinnedCount)
        .sensoryFeedback(.selection, trigger: reorderTicks)
        .sheet(item: $editing) { draft in
            ShortcutEditor(draft: draft)
        }
        .alert("Pinned is full", isPresented: $pinsFull) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("You can pin up to \(USSDShortcutList.maxPinned) codes. Unpin one to make room.")
        }
        .sheet(item: $details, onDismiss: runAfterDetails) { shortcut in
            ShortcutDetailSheet(
                shortcut: shortcut,
                onEdit: {
                    afterDetails = .edit(ShortcutDraft(shortcut))
                    details = nil
                },
                onDial: {
                    afterDetails = .dial(shortcut.code)
                    details = nil
                },
                onDelete: {
                    afterDetails = .delete(shortcut)
                    details = nil
                }
            )
        }
        .deleteCodeDialog(
            isPresented: Binding(get: { codeToDelete != nil }, set: { if !$0 { codeToDelete = nil } })
        ) {
            if let codeToDelete { delete(codeToDelete) }
        }
        .dialFailureAlert()
        #if DEBUG
        // -buyNew: the editor for a new code; -buyEdit: editing the first;
        // -buyDetails: the first code's details.
        .task {
            try? await Task.sleep(for: .milliseconds(600))
            if DebugLaunch.arguments.contains("-buyNew") { editing = ShortcutDraft() }
            if DebugLaunch.arguments.contains("-buyEdit"), let first = shortcuts.shortcuts.first { editing = ShortcutDraft(first) }
            if DebugLaunch.arguments.contains("-buyDetails") { details = shortcuts.shortcuts.first }
            if DebugLaunch.arguments.contains("-buyArrange"), shortcuts.pinned.count > 1 { arranging = true }
        }
        #endif
    }

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                // The pinned codes need no title: they lead the page.
                if !shortcuts.pinned.isEmpty {
                    pinnedGrid
                        .padding(.bottom, 24)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                if !shortcuts.unpinned.isEmpty {
                    sectionTitle("Your codes")
                    VStack(spacing: 10) {
                        ForEach(shortcuts.unpinned) { shortcut in
                            ShortcutItem(
                                shortcut: shortcut,
                                onOpen: { details = shortcut },
                                onDial: { dial(shortcut.code) }
                            )
                            // Lifted as a transaction's row is, from the
                            // screen's whole width with its own preview that
                            // wide, so the menu opens under the row from its
                            // left edge; a row inside the page's margins got
                            // its menu centred over it.
                            .padding(.horizontal, StarHashMetrics.screenPadding)
                            .contentShape(.contextMenuPreview, Rectangle())
                            .contextMenu {
                                Button(shortcuts.canPin ? "Pin" : "Pinned is full", symbol: "pin") { afterMenu { pin(shortcut, true) } }
                                    .disabled(!shortcuts.canPin)
                                Button("Edit", symbol: "pencil") { editing = ShortcutDraft(shortcut) }
                                Button(role: .destructive) { afterMenu { requestDelete(shortcut) } } label: { DestructiveMenuLabel("Delete") }
                            } preview: {
                                ShortcutItem(shortcut: shortcut, onOpen: {}, onDial: {})
                                    .frame(width: codeWidth)
                                    .padding(.vertical, ActivityLayout.rowPreviewInset)
                                    .frame(width: codeWidth + 2 * StarHashMetrics.screenPadding)
                                    .background(Color.starhashBackground)
                            }
                            .padding(.horizontal, -StarHashMetrics.screenPadding)
                            .accessibilityAction(named: "Pin") { pin(shortcut, true) }
                            .accessibilityAction(named: "Delete") { requestDelete(shortcut) }
                            .buySwipeToPin { pin(shortcut, true) }
                            .activitySwipeToDelete { delete(shortcut) }
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.9, anchor: .top).combined(with: .opacity),
                                removal: .scale(scale: 0.85).combined(with: .opacity)
                            ))
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { codeWidth = $0 }
                }
            }
            .padding(.horizontal, StarHashMetrics.screenPadding)
            .padding(.top, ActivityLayout.contentTop)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        // A finger on a tile while arranging moves the tile, not the page.
        .scrollDisabled(arranging)
        .starhashSoftEdge()
        .activitySwipeActionsContainer()
        .starhashReadableScrollContent()
        .starhashTabBarFollowsScroll()
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(catalog: title)
            .starhashFont(17, weight: .semibold, relativeTo: .headline)
            .foregroundStyle(Color.starhashSecondaryText)
            .accessibilityAddTraits(.isHeader)
            .padding(.leading, 16)
            .padding(.bottom, 10)
    }

    /// The pinned codes, four to a row in two rows at most, every row
    /// centred, bigger the fewer there are (`PinnedLayout`): one pinned code
    /// sits alone in the middle, and the rest slide aside and shrink as more
    /// are pinned. A tap dials at once; options open on a long press, among
    /// them Rearrange. Arranging, the tiles wiggle and the one under the
    /// finger follows it, drawn over the grid while its own place stays
    /// empty, as the others part around it.
    private var pinnedGrid: some View {
        let pinned = shortcuts.pinned
        return PinnedLayout(spacing: 10) {
            ForEach(Array(pinned.enumerated()), id: \.element.id) { index, shortcut in
                pinnedItem(shortcut, index: index)
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.5).combined(with: .opacity),
                        removal: .scale(scale: 0.8).combined(with: .opacity)
                    ))
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
        .coordinateSpace(.named(PinnedLayout.space))
        .overlay(alignment: .topLeading) { draggedTile(in: pinned) }
        .onChange(of: pinned.count) { _, count in
            if count < 2 { arranging = false }
        }
        .onChange(of: arrangeDragActive) { _, active in
            if !active { settleDraggedTile() }
        }
    }

    @ViewBuilder
    private func pinnedItem(_ shortcut: USSDShortcut, index: Int) -> some View {
        if arranging {
            PinnedTileFace(shortcut: shortcut)
                .modifier(Wiggle(isOn: !reduceMotion && dragID != shortcut.id, seed: index))
                // Its place stays while it is under the finger, empty; set
                // outside the wiggle, whose easing would fade it back in.
                .opacity(dragID == shortcut.id ? 0 : 1)
                .gesture(arrangeDrag(shortcut))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(shortcut.name)
                .accessibilityHint("Drag to move it")
                .accessibilityAction(named: "Move Earlier") { movePinned(shortcut, by: -1) }
                .accessibilityAction(named: "Move Later") { movePinned(shortcut, by: 1) }
        } else {
            PinnedTile(shortcut: shortcut) { dial(shortcut.code) }
                .contextMenu {
                    if shortcuts.pinned.count > 1 {
                        Button("Rearrange", symbol: "arrow.left.arrow.right") {
                            afterMenu { withAnimation(.smooth(duration: 0.3)) { arranging = true } }
                        }
                    }
                    Button("Unpin", symbol: "pin.slash") { afterMenu { pin(shortcut, false) } }
                    Button("Details", symbol: "info.circle") { details = shortcut }
                    Button("Edit", symbol: "pencil") { editing = ShortcutDraft(shortcut) }
                    Button(role: .destructive) { afterMenu { requestDelete(shortcut) } } label: { DestructiveMenuLabel("Delete") }
                }
                .accessibilityAction(named: "Unpin") { pin(shortcut, false) }
                .accessibilityAction(named: "Move Earlier") { movePinned(shortcut, by: -1) }
                .accessibilityAction(named: "Move Later") { movePinned(shortcut, by: 1) }
                .accessibilityAction(named: "Details") { details = shortcut }
                .accessibilityAction(named: "Delete") { requestDelete(shortcut) }
        }
    }

    /// The tile under the finger, lifted a little, over the grid.
    @ViewBuilder
    private func draggedTile(in pinned: [USSDShortcut]) -> some View {
        if let dragID, let shortcut = pinned.first(where: { $0.id == dragID }) {
            let size = PinnedLayout(spacing: 10).frames(count: pinned.count, width: gridWidth).first?.size ?? .zero
            LiftedPinnedTile(shortcut: shortcut, size: size, drag: drag, grabOffset: grabOffset)
        }
    }

    /// Settles the lifted tile into its place: on release, or when the drag
    /// is cancelled.
    private func settleDraggedTile() {
        guard let dragID else { return }
        let pinned = shortcuts.pinned
        let frames = PinnedLayout(spacing: 10).frames(count: pinned.count, width: gridWidth)
        guard let index = pinned.firstIndex(where: { $0.id == dragID }), frames.indices.contains(index) else {
            self.dragID = nil
            return
        }
        let home = CGPoint(x: frames[index].midX + grabOffset.width, y: frames[index].midY + grabOffset.height)
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            drag.point = home
        } completion: {
            // The lifted copy and the tile in its place swap in one frame,
            // with no fade between them.
            var instant = SwiftUI.Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { self.dragID = nil }
        }
    }

    /// Picks the tile up where the finger lands, keeps it under the finger,
    /// and moves it into whichever place its centre is nearest.
    private func arrangeDrag(_ shortcut: USSDShortcut) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(PinnedLayout.space))
            .updating($arrangeDragActive) { _, active, _ in active = true }
            .onChanged { value in
                let layout = PinnedLayout(spacing: 10)
                let pinned = shortcuts.pinned
                let frames = layout.frames(count: pinned.count, width: gridWidth)
                guard let index = pinned.firstIndex(where: { $0.id == shortcut.id }), frames.indices.contains(index) else { return }
                if dragID == nil {
                    let frame = frames[index]
                    grabOffset = CGSize(width: value.startLocation.x - frame.midX, height: value.startLocation.y - frame.midY)
                    drag.point = value.location
                    dragID = shortcut.id
                    TapHaptic.play(.medium)
                    return
                }
                drag.point = value.location
                let centre = CGPoint(x: value.location.x - grabOffset.width, y: value.location.y - grabOffset.height)
                let nearest = frames.indices.min { a, b in
                    hypot(frames[a].midX - centre.x, frames[a].midY - centre.y)
                        < hypot(frames[b].midX - centre.x, frames[b].midY - centre.y)
                }
                if let nearest, nearest != index {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        shortcuts.movePinned(shortcut.id, to: pinned[nearest].id)
                    }
                    reorderTicks += 1
                }
            }

    }

    /// VoiceOver's reordering: one place earlier or later.
    private func movePinned(_ shortcut: USSDShortcut, by step: Int) {
        let pinned = shortcuts.pinned
        guard let index = pinned.firstIndex(where: { $0.id == shortcut.id }),
              pinned.indices.contains(index + step) else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
            shortcuts.movePinned(shortcut.id, to: pinned[index + step].id)
        }
    }

    /// A change asked for from a context menu, made once the menu has
    /// closed: made at once, the menu's preview would drift back to where
    /// the code no longer is while the tiles move under it.
    private func afterMenu(_ change: @escaping @MainActor () -> Void) {
        Task {
            try? await Task.sleep(for: .milliseconds(380))
            change()
        }
    }

    /// Pins or unpins; with eight pinned, a swipe to pin explains instead.
    private func pin(_ shortcut: USSDShortcut, _ isPinned: Bool) {
        var pinned = false
        // A spring, so the tiles settle into their new places.
        withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
            pinned = shortcuts.setPinned(shortcut.id, isPinned)
        }
        if pinned {
            pinnedCount += 1
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            pinsFull = true
        }
    }

    private func runAfterDetails() {
        switch afterDetails {
        case .edit(let draft): editing = draft
        case .dial(let code): dial(code)
        case .delete(let shortcut): requestDelete(shortcut)
        case nil: break
        }
        afterDetails = nil
    }

    /// Asks first, unless Don't Ask Again was chosen. A swipe deletes at
    /// once, as in Activity: the swipe is the deliberate gesture.
    private func requestDelete(_ shortcut: USSDShortcut) {
        if confirmDeletes {
            codeToDelete = shortcut
        } else {
            delete(shortcut)
        }
    }

    private func delete(_ shortcut: USSDShortcut) {
        withAnimation(.smooth(duration: 0.3)) { shortcuts.remove(shortcut.id) }
        deletedCount += 1
    }

    private func dial(_ code: String) {
        dialler.dial(code)
    }
}

/// One code, on its own: a concise Total card (its symbol
/// on a tile, its name, the code) that opens its details, and beside it, apart, the button
/// that dials it, in Liquid Glass tinted the accent, so starting a code is
/// one clear thing.
private struct ShortcutItem: View {
    let shortcut: USSDShortcut
    let onOpen: () -> Void
    let onDial: () -> Void

    /// Either half held: the card and its call button press together, and
    /// a long press lifts them together into the menu, as one button.
    @State private var isPressed = false

    private let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

    var body: some View {
        HStack(spacing: 10) {
            Button {
                TapHaptic.play()
                onOpen()
            } label: {
                HStack(spacing: 14) {
                    // The symbol alone, in the accent, with no tile behind it.
                    Image(symbol: shortcut.symbol ?? ShortcutSymbols.plain)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Color.starhashAccentGraphic)
                        .frame(width: 40, height: 40)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(shortcut.name)
                            .starhashFont(17, weight: .semibold, relativeTo: .headline)
                            .foregroundStyle(Color.starhashPrimaryText)
                            .lineLimit(2)
                        Text(shortcut.code)
                            .font(.starhashNumber(14, weight: .semibold, relativeTo: .subheadline))
                            .foregroundStyle(Color.starhashTertiaryText)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
                // Outlined, as a transaction's details and Settings' cards.
                .starhashOutlinedTile(in: shape)
                .contentShape(shape)
            }
            .buttonStyle(SharedPressButtonStyle(isPressed: $isPressed))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(shortcut.name)
            .accessibilityValue(shortcut.code)
            .accessibilityHint("Shows its details")
            .accessibilityAddTraits(.isButton)

            Button {
                TapHaptic.play(.medium)
                onDial()
            } label: {
                Image(symbol: "phone.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Color.callGlyph)
                    // The card's shape and height, so the two read as a pair.
                    .frame(width: 68, height: 68)
                    .contentShape(shape)
                    .background(Color.callSolidFill, in: shape)
                    .starhashGlass(in: shape, tint: .callGlassTint)
            }
            .buttonStyle(SharedPressButtonStyle(isPressed: $isPressed))
            .accessibilityLabel("Dial \(shortcut.name)")
            .accessibilityHint("Dials \(shortcut.code)")
        }
        .scaleEffect(isPressed ? 0.96 : 1)
        .opacity(isPressed ? 0.88 : 1)
        .animation(.snappy(duration: 0.18), value: isPressed)
        // The menu's preview is the whole pair.
        .contentShape(.contextMenuPreview, shape)
    }
}

/// A button that draws nothing while pressed but says so through
/// `isPressed`, so several buttons can press as one; silent, as each plays
/// its haptic when its tap lands (a long press opens a menu of its own).
private struct SharedPressButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, pressed in
                isPressed = pressed
            }
    }
}

/// A pinned code: a portrait Total card with its bare
/// symbol in the middle and its name at the foot, and nothing else. A tap dials at
/// once; its options open on a long press. The symbol and name scale with
/// the tile, sized by `PinnedLayout`.
private struct PinnedTile: View {
    let shortcut: USSDShortcut
    let onDial: () -> Void

    var body: some View {
        Button {
            TapHaptic.play(.medium)
            onDial()
        } label: {
            PinnedTileFace(shortcut: shortcut)
                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 20, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle(pressHaptic: false))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dial \(shortcut.name)")
        .accessibilityValue(shortcut.code)
        .accessibilityAddTraits(.isButton)
    }
}

/// What a pinned tile shows, as large as `PinnedLayout` makes it: the
/// Total card, the symbol and the name, in fixed zones.
private struct PinnedTileFace: View {
    let shortcut: USSDShortcut

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    let height = proxy.size.height
                    // Both in proportion to the tile, so a lone tile
                    // (160pt wide) carries a symbol and name as big as it
                    // is, and four to a row (about 88pt) stay neat.
                    let iconSize = width * 0.3
                    let nameSize = min(20, max(13, width * 0.125))
                    // Fixed zones, the same on every tile whatever the
                    // name: the symbol centred in the upper part, in a
                    // square box so every symbol shares one centre, and
                    // the name from one line down, top-aligned, so one-
                    // and two-line names start level.
                    VStack(spacing: 0) {
                        Image(symbol: shortcut.symbol ?? ShortcutSymbols.plain)
                            .font(.system(size: iconSize, weight: .semibold))
                            .foregroundStyle(Color.starhashAccentGraphic)
                            .frame(width: iconSize * 1.4, height: iconSize * 1.4)
                            .frame(maxWidth: .infinity)
                            .frame(height: height * 0.6)
                            .accessibilityHidden(true)
                        Text(shortcut.name)
                            .starhashFont(nameSize, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(Color.starhashPrimaryText)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, width * 0.07)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                    .frame(width: width, height: height)
                }
            }
            .starhashOutlinedTile(in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// The Home Screen's wiggle while arranging: a small rock back and forth,
/// each tile a touch out of step with the next.
private struct Wiggle: ViewModifier {
    let isOn: Bool
    let seed: Int

    /// One view whether rocking or not: swapping views would cancel the
    /// drag that turns it off.
    func body(content: Content) -> some View {
        content.phaseAnimator([false, true]) { view, phase in
            view.rotationEffect(.degrees(isOn ? (phase ? 1.6 : -1.6) : 0))
        } animation: { _ in
            .easeInOut(duration: 0.13 + Double(seed % 3) * 0.015)
        }
    }
}

/// The pinned tiles, 3:2 standing, and the fewer there are the bigger: one
/// or two are a half row wide each, three a third, and four or more a
/// quarter. Four to a row at most, the rest on a second, and every row
/// centred, so one to four sit centred in one row and five to eight make a
/// row of four over a centred row of the rest. A layout, so a change of
/// count slides and resizes each tile inside the change's animation.
struct PinnedLayout: Layout {
    var spacing: CGFloat = 10
    /// Width over height: 3:2, standing, so two wide by three tall.
    var aspect: CGFloat = 2.0 / 3.0
    /// A lone tile or two would stand too tall at half the row's width.
    var maxTileHeight: CGFloat = 240

    /// Tiles to a row at most.
    static let perRow = 4

    /// How many of the row's width each tile takes: two for one or two
    /// tiles, three for three, four from four on.
    static func sizing(for count: Int) -> Int {
        min(perRow, max(2, count))
    }

    private func metrics(width: CGFloat, count: Int) -> (tile: CGSize, rows: Int) {
        let share = Self.sizing(for: count)
        let fitted = max(0, (width - spacing * CGFloat(share - 1)) / CGFloat(share))
        let tileWidth = min(fitted, maxTileHeight * aspect)
        let tile = CGSize(width: tileWidth, height: tileWidth / aspect)
        let rows = count == 0 ? 0 : (count + Self.perRow - 1) / Self.perRow
        return (tile, rows)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        let m = metrics(width: width, count: subviews.count)
        let height = CGFloat(m.rows) * m.tile.height + CGFloat(max(0, m.rows - 1)) * spacing
        return CGSize(width: width, height: height)
    }

    /// The coordinate space arranging measures the finger in.
    static let space = "pinned"

    /// Each tile's frame in a grid `width` wide, from its top left: what
    /// arranging finds the finger's place with, and the layout places by.
    func frames(count: Int, width: CGFloat) -> [CGRect] {
        let m = metrics(width: width, count: count)
        return (0..<count).map { index in
            let row = index / Self.perRow
            let column = index % Self.perRow
            let inRow = min(Self.perRow, count - row * Self.perRow)
            let rowWidth = CGFloat(inRow) * m.tile.width + CGFloat(inRow - 1) * spacing
            let x = (width - rowWidth) / 2 + CGFloat(column) * (m.tile.width + spacing)
            let y = CGFloat(row) * (m.tile.height + spacing)
            return CGRect(origin: CGPoint(x: x, y: y), size: m.tile)
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = frames(count: subviews.count, width: bounds.width)
        for (index, frame) in zip(subviews.indices, frames) {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }
}

extension View {
    /// A swipe in from the left pins a code, as a swipe from the right
    /// deletes it. iOS 27 and later; the context menu pins on earlier ones.
    func buySwipeToPin(_ onPin: @escaping () -> Void) -> some View {
        modifier(BuySwipeToPin(onPin: onPin))
    }
}

private struct BuySwipeToPin: ViewModifier {
    let onPin: () -> Void

    /// The row's width, which tells an armed full swipe from a long drag.
    @State private var rowWidth: CGFloat = 0

    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            content
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    Button(action: onPin) {
                        FullSwipeGlyph(symbol: "pin.fill", rowWidth: rowWidth)
                    }
                    .tint(Color.starhashSystemTint)
                    .accessibilityLabel("Pin")
                }
        } else {
            content
        }
    }
}

/// Pin's glyph in its swipe button: centred while the button grows with the
/// finger, then at the button's end by the row once a full swipe is armed
/// (the haptic) and the button stretches across the row, as the system moves
/// Delete's trash to the row's side of its button. The system leaves a
/// leading action's glyph in the middle of the stretched button.
///
/// The system resizes the button a frame at a time, so the glyph's move is
/// animated here rather than left to follow the button: it glides between
/// the middle and the end over the system's own fifth of a second.
private struct FullSwipeGlyph: View {
    let symbol: String
    let rowWidth: CGFloat

    @State private var isArmed = false

    /// The button's width as a share of the row's past which the swipe is
    /// armed, measured on iOS 27.2 with both edges: a drag arms the full
    /// swipe with the button at about 0.72 of the row, and the button then
    /// widens past 0.9; drawn back, it stays armed down to about 0.75.
    private static let armedShare: CGFloat = 0.74

    var body: some View {
        let armedWidth = rowWidth * Self.armedShare
        FullSwipeGlyphLayout(toEnd: isArmed ? 1 : 0) {
            Image(symbol: symbol)
        }
        .onGeometryChange(for: Bool.self) { proxy in
            armedWidth > 0 && proxy.size.width > armedWidth
        } action: { armed in
            withAnimation(.smooth(duration: 0.2)) { isArmed = armed }
        }
    }
}

/// Places the glyph `toEnd` of the way from the button's middle to the
/// centre of its rounded end by the row, reckoned from the button's size in
/// each frame, so the glyph keeps up with the button while it glides.
private struct FullSwipeGlyphLayout: Layout {
    var toEnd: CGFloat

    var animatableData: CGFloat {
        get { toEnd }
        set { toEnd = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let glyph = subviews.first?.sizeThatFits(.unspecified) ?? .zero
        return CGSize(width: proposal.width ?? glyph.width, height: proposal.height ?? glyph.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let glyph = subviews.first else { return }
        let end = max(bounds.midX, bounds.maxX - bounds.height / 2)
        let x = bounds.midX + (end - bounds.midX) * toEnd
        glyph.place(at: CGPoint(x: x, y: bounds.midY), anchor: .center, proposal: .unspecified)
    }
}

/// A code's details, after Keaser's expense details, sized to what it
/// shows: a close button, the title and Edit across the top, the code's
/// symbol and name on their own, a card with its code and note as rows,
/// then Dial and the delete button under it.
private struct ShortcutDetailSheet: View {
    let shortcut: USSDShortcut
    let onEdit: () -> Void
    let onDial: () -> Void
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 440

    var body: some View {
        VStack(spacing: 0) {
            header

            VStack(spacing: 14) {
                // The symbol and name on their own, above the card.
                VStack(spacing: 10) {
                    // The symbol alone, with no tile behind it, as on Buy.
                    Image(symbol: shortcut.symbol ?? ShortcutSymbols.plain)
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(Color.sheetBrandText)
                        .frame(height: 56)
                        .accessibilityHidden(true)
                    Text(shortcut.name)
                        .font(.sheet(21, .bold, relativeTo: .title2))
                        .foregroundStyle(Color.sheetBrandText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 4)

                VStack(spacing: 0) {
                    SheetInfoRow("Code", shortcut.code)
                    if let detail = shortcut.detail {
                        SheetDivider()
                        SheetInfoRow(label: "Note") {
                            SheetValueText(text: detail)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .sheetCard()

                VStack(spacing: 10) {
                    Button(action: onDial) {
                        Text("Dial \(shortcut.code)")
                    }
                    .buttonStyle(.sheetPrimary)
                    DeleteButton("Delete Code", action: onDelete)
                }
                .padding(.top, 4)
                .padding(.bottom, 14)
            }
            .padding(.horizontal, 18)
        }
        .sheetHeight($height)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Into the home indicator's inset, as Turn Off Auto-verify's: iOS
        // adds that inset to the detent, so the detent leaves it out.
        .ignoresSafeArea(.container, edges: .bottom)
        .sheetGlass(detents: [.height(height - 4)])
    }

    /// Keaser's: close on the left, the title, Edit on the right.
    private var header: some View {
        ZStack {
            Text("Code")
                .font(.sheetLargeTitle)
                .tracking(StarHashTracking.display(32))
                .foregroundStyle(Color.sheetBrandText)
                .lineLimit(1)
                .padding(.horizontal, 80)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button { dismiss() } label: {
                    SheetGlassGlyph(symbol: "xmark")
                }
                .buttonStyle(.hapticPlain)
                .accessibilityLabel("Close")
                Spacer()
                Button(action: onEdit) {
                    Text("Edit")
                        .font(.sheet(16, .semibold, relativeTo: .body))
                        .foregroundStyle(Color.starhashPrimaryText)
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .contentShape(Capsule())
                        .starhashGlass(interactive: true, tint: .sheetControlTint)
                }
                .buttonStyle(.hapticPlain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 8)
    }
}

/// The symbols a code can wear, chosen in the editor's grid: money, bills
/// and the places a code is dialled for.
enum ShortcutSymbols {
    /// For a code with none chosen.
    static let plain = "number"

    static let all: [String] = [
        "number", "checkmark.seal.fill", "banknote.fill", "gift.fill", "parkingsign",
        "phone.fill", "antenna.radiowaves.left.and.right", "wifi", "bolt.fill", "drop.fill",
        "tv.fill", "cart.fill", "bag.fill", "fork.knife", "car.fill",
        "bus.fill", "airplane", "fuelpump.fill", "house.fill", "building.columns.fill",
        "graduationcap.fill", "cross.case.fill", "heart.fill", "ticket.fill", "film.fill",
        "gamecontroller.fill", "creditcard.fill", "arrow.left.arrow.right", "lock.fill", "star.fill",
    ]
}

/// What the editor works on: a new code (no id) or a copy of one to change.
struct ShortcutDraft: Identifiable {
    let id = UUID()
    var editing: USSDShortcut.ID?
    var name = ""
    var code = ""
    var detail = ""
    var symbol = ShortcutSymbols.plain

    init() {}

    init(_ shortcut: USSDShortcut) {
        editing = shortcut.id
        name = shortcut.name
        code = shortcut.code
        detail = shortcut.detail ?? ""
        symbol = shortcut.symbol ?? ShortcutSymbols.plain
    }
}

/// Adds or edits a code, after Keaser's New Category, in StarHash's sheet
/// language: the title between a close button on the left and the confirm
/// button on the right, then the chosen symbol on a tile at the left with
/// the name, the code and a note as capsule fields beside it. Tapping the
/// symbol opens the grid of symbols under them, the chosen one ringed.
/// Editing, Delete Code is the sheet's big red button at the foot.
private struct ShortcutEditor: View {
    @Environment(USSDShortcutList.self) private var shortcuts
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var code: String
    @State private var detail: String
    @State private var symbol: String
    /// The whole scroll's height, for its bounce (unused otherwise).
    @State private var height: CGFloat = 420
    /// The sheet's height comes from these: the big title's, the
    /// content's without the symbols, and the symbols' card's.
    @State private var titleHeight: CGFloat = 66
    @State private var baseHeight: CGFloat = 340
    @State private var gridHeight: CGFloat = 0
    /// The grid of symbols, shown once the big symbol is tapped. No initial
    /// value here: the `@State` macro keeps it over the one `init` sets, so
    /// `-buySymbols` opened with the grid closed.
    @State private var choosesSymbol: Bool
    /// Each symbol's taps, for its bounce.
    @State private var taps: [String: Int] = [:]
    /// The grid closing after a choice, waiting on the big symbol's turn.
    @State private var closing: Task<Void, Never>?
    @State private var asksDelete = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Preferences.confirmDeletes) private var confirmDeletes: Bool
    @FocusState private var focused: Field?

    private let editing: USSDShortcut.ID?

    private enum Field { case name, code, detail }

    init(draft: ShortcutDraft) {
        editing = draft.editing
        _name = State(initialValue: draft.name)
        _code = State(initialValue: draft.code)
        _detail = State(initialValue: draft.detail)
        _symbol = State(initialValue: draft.symbol)
        #if DEBUG
        _choosesSymbol = State(initialValue: DebugLaunch.arguments.contains("-buySymbols"))
        #else
        _choosesSymbol = State(initialValue: false)
        #endif
    }

    private var validCode: String? { USSDShortcut.code(from: code) }
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && validCode != nil
    }
    /// Only once the code is closed with a # and still is not one.
    private var showsCodeHint: Bool {
        !code.isEmpty && validCode == nil && code.hasSuffix("#")
    }

    /// Between the fields and the symbols' card.
    private static let gridGap: CGFloat = 14

    /// The title, the content and, open, the symbols' card, with Beam's
    /// 8pt margin.
    private var sheetHeight: CGFloat {
        titleHeight + baseHeight + 8 + (choosesSymbol ? gridHeight + Self.gridGap : 0)
    }

    var body: some View {
        // Sized to what it shows, growing as the symbols open; scrolls only
        // when that is more than the screen (the largest text sizes), its
        // title collapsing between the two buttons as it does.
        let open = choosesSymbol
        let slot = gridHeight + Self.gridGap
        CollapsingSheetScroll(
            title: editing == nil ? "New Code" : "Edit Code",
            contentHeight: $height,
            titleHeight: $titleHeight
        ) {
            closeButton
        } trailing: {
            saveButton
        } content: {
            VStack(spacing: 0) {
                // The symbol on the left, as tall as the three fields
                // beside it.
                HStack(alignment: .top, spacing: 12) {
                    symbolButton
                    fields
                }
                .fixedSize(horizontal: false, vertical: true)

                symbolSlot

                if showsCodeHint {
                    hint
                        .padding(.top, 14)
                        .transition(.opacity)
                }

                if let editing {
                    DeleteButton("Delete Code") {
                        if confirmDeletes {
                            asksDelete = true
                        } else {
                            shortcuts.remove(editing)
                            dismiss()
                        }
                    }
                    .padding(.top, 24)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 20)
            // Everything but the symbols, worked out from the layout it was
            // measured in (open or closed), so the two heights never jump
            // while the card opens or closes.
            .onGeometryChange(for: CGFloat.self) { $0.size.height - (open ? slot : 0) } action: { baseHeight = $0 }
        }
        // What moves stays drawn while the sheet's own edge catches up with
        // it, rather than cut at the height it is going to.
        .scrollClipDisabled()
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .modifier(EditorSheetHeight(height: sheetHeight))
        .deleteCodeDialog(isPresented: $asksDelete, asAlert: true) {
            guard let editing else { return }
            shortcuts.remove(editing)
            dismiss()
        }
        .animation(.smooth(duration: 0.2), value: showsCodeHint)
        .onAppear { if editing == nil { focused = .name } }
        .onDisappear { closing?.cancel() }
        #if DEBUG
        // -buyChoose <symbol>: the symbols open, then <symbol> is chosen,
        // to record the card opening, the turn and the card closing.
        .task {
            guard let option = DebugLaunch.value(after: "-buyChoose") else { return }
            try? await Task.sleep(for: .seconds(1.5))
            setChoosesSymbol(true)
            try? await Task.sleep(for: .seconds(1.5))
            choose(option)
        }
        #endif
    }

    /// The symbols opening and closing, the sheet's height with them.
    private static let sheetSpring = Animation.smooth(duration: 0.42)

    /// Opens or closes the symbols, the sheet growing or shrinking with them.
    private func setChoosesSymbol(_ open: Bool) {
        closing?.cancel()
        guard open != choosesSymbol else { return }
        focused = nil
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : Self.sheetSpring) {
            choosesSymbol = open
        }
    }

    /// Keaser's: the title between a close button and the confirm one.
    private var closeButton: some View {
        Button { dismiss() } label: {
            SheetGlassGlyph(symbol: "xmark")
        }
        .buttonStyle(.hapticPlain)
        .accessibilityLabel("Close")
    }

    private var saveButton: some View {
        Button(action: save) {
            SheetGlassGlyph(symbol: "checkmark")
        }
        .buttonStyle(.hapticPlain)
        .disabled(!canSave)
        .opacity(canSave ? 1 : 0.4)
        .accessibilityLabel(editing == nil ? "Add" : "Save")
    }

    /// The chosen symbol on a tile as tall as the fields beside it, with
    /// Change under it: a tap opens the grid of symbols, another closes it.
    private var symbolButton: some View {
        Button {
            setChoosesSymbol(!choosesSymbol)
        } label: {
            VStack(spacing: 0) {
                Spacer(minLength: 8)
                // A new choice turns the symbol over, like a coin, to it.
                TurningSymbol(symbol: symbol)
                    .frame(height: 56)
                Spacer(minLength: 8)
                Text(choosesSymbol ? "Done" : "Change")
                    .font(.sheet(13, .semibold, relativeTo: .footnote))
                    .contentTransition(.opacity)
                    .foregroundStyle(Color.starhashOnInk)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Color.starhashInk, in: Capsule())
                    .padding(.bottom, 12)
            }
            .frame(width: 112)
            .frame(maxHeight: .infinity)
            .starhashContainer(.sheetSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .animation(.snappy(duration: 0.2), value: choosesSymbol)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("Symbol")
        .accessibilityHint(choosesSymbol ? "Closes the symbols" : "Opens the symbols to choose from")
    }

    private var fields: some View {
        VStack(spacing: 10) {
            capsuleField("Name", text: $name, field: .name)
                .textInputAutocapitalization(.sentences)
                .submitLabel(.next)
                .onSubmit { focused = .code }
            capsuleField("Code, e.g. *182*7*1#", text: $code, field: .code)
                .keyboardType(.phonePad)
                .accessibilityLabel("Code")
            capsuleField("Note (optional)", text: $detail, field: .detail)
                .textInputAutocapitalization(.sentences)
                .submitLabel(.done)
        }
    }

    /// Only for a code that is not one: the fields and their placeholder
    /// say enough otherwise.
    private var hint: some View {
        Text("This isn't a valid code. Use only numbers, * and #, starting with * or # and ending with #.")
            .font(.sheetSubheadline)
            .foregroundStyle(Color.starhashDestructive)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
    }

    /// Keaser's field: a capsule, its text from the left beside the symbol.
    private func capsuleField(_ prompt: String, text: Binding<String>, field: Field) -> some View {
        TextField(prompt, text: text, prompt: Text(catalog: prompt).foregroundStyle(Color.sheetSecondaryText))
            .font(.sheet(17, .medium, relativeTo: .body))
            .foregroundStyle(Color.starhashPrimaryText)
            .autocorrectionDisabled()
            .focused($focused, equals: field)
            .padding(.horizontal, 18)
            .frame(minHeight: 52)
            .starhashContainer(.sheetSurface, in: Capsule())
    }

    /// The symbols' card under the fields, always laid out so its height is
    /// known, and shown by opening its slot: the card's edge comes down (or
    /// goes up) with the sheet's, its symbols sharpening in (or blurring
    /// away ahead of it), so nothing is ever drawn over anything else.
    private var symbolSlot: some View {
        let open = choosesSymbol
        // Equatable, so the card is not built again as it opens or closes:
        // only a new choice or a tap changes it.
        return SymbolGrid(chosen: symbol, taps: taps, onChoose: choose)
            .equatable()
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { gridHeight = $0 }
            // Quicker than the sheet going out, so the symbols have gone
            // before the button below passes them; in with it coming in.
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: open ? 0.35 : 0.16)) { card in
                card
                    .opacity(open ? 1 : 0)
                    .blur(radius: open || reduceMotion ? 0 : 10)
                    .scaleEffect(open || reduceMotion ? 1 : 0.94, anchor: .top)
            }
            .frame(height: open ? gridHeight : 0, alignment: .top)
            .mask(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .padding(.top, open ? Self.gridGap : 0)
            .allowsHitTesting(open)
            .accessibilityHidden(!open)
    }

    /// A symbol tapped: it hops and takes the ring, the big symbol turns
    /// over to it, and as the turn lands the card closes.
    private func choose(_ option: String) {
        taps[option, default: 0] += 1
        guard option != symbol else {
            setChoosesSymbol(false)
            return
        }
        symbol = option
        closing?.cancel()
        closing = Task {
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 200 : 380))
            guard !Task.isCancelled else { return }
            setChoosesSymbol(false)
        }
    }

    private func save() {
        let saved = if let editing {
            shortcuts.update(editing, name: name, code: code, detail: detail, symbol: symbol)
        } else {
            shortcuts.add(name: name, code: code, detail: detail, symbol: symbol)
        }
        guard saved else { return }
        // Played here, as the sheet goes, which a view-bound haptic would
        // not outlive.
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}

/// The editor's sheet at `height`, set again every frame as it animates: the
/// sheet's edge and the content inside it run off the one animation, so
/// they move as one. (Moving between two detents runs the system's own
/// spring, which lands a frame or two apart from SwiftUI's.)
private struct EditorSheetHeight: ViewModifier, Animatable {
    var height: CGFloat

    var animatableData: CGFloat {
        get { height }
        set { height = newValue }
    }

    func body(content: Content) -> some View {
        content.sheetGlass(detents: [.height(height)])
    }
}

/// Every symbol a code can wear, five to a row, in a card: a tap chooses
/// it, and the chosen one is ringed.
private struct SymbolGrid: View, Equatable {
    let chosen: String
    /// Each symbol's taps, for its hop.
    let taps: [String: Int]
    let onChoose: (String) -> Void

    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.chosen == b.chosen && a.taps == b.taps
    }

    /// The symbols five to a row.
    private static let rows: [[String]] = stride(from: 0, to: ShortcutSymbols.all.count, by: 5).map {
        Array(ShortcutSymbols.all[$0 ..< min($0 + 5, ShortcutSymbols.all.count)])
    }

    var body: some View {
        // Not lazy: a lazy grid drops the rows outside its frame the moment
        // the slot starts to close, where every row should blur away.
        // Rows close enough that the open sheet still fits under the
        // status bar: past that the sheet stops while its content goes on
        // growing, and the button below the card slides down.
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(Self.rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { option in
                        cell(option)
                    }
                }
            }
        }
        .padding(12)
        .sheetCard()
        .animation(.snappy(duration: 0.2), value: chosen)
    }

    private func cell(_ option: String) -> some View {
        let isChosen = option == chosen
        return Button {
            onChoose(option)
        } label: {
            Image(symbol: option)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Color.starhashPrimaryText)
                // A little hop under the finger.
                .symbolEffect(.bounce.down, options: .speed(1.5), value: taps[option, default: 0])
                .frame(width: 48, height: 48)
                .background(Color.sheetChip.opacity(isChosen ? 1 : 0.55), in: Circle())
                .overlay {
                    Circle()
                        .strokeBorder(Color.starhashPrimaryText, lineWidth: isChosen ? 2 : 0)
                        .padding(-4)
                }
                .frame(width: 56, height: 56)
                .contentShape(Circle())
        }
        .buttonStyle(.hapticPlain)
        .accessibilityLabel(option.replacingOccurrences(of: ".fill", with: "").replacingOccurrences(of: ".", with: " "))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .frame(maxWidth: .infinity)
    }
}

/// The editor's big symbol. A new one turns it over like a coin about its
/// upright: the old symbol turns away to its edge, the new one comes round
/// from the other side, swelling a little, and rocks past and back as it
/// lands. With Reduce Motion the two cross-fade.
private struct TurningSymbol: View {
    let symbol: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The turn's two faces: the symbol going and the one coming. Drawn
    /// from here, never from `symbol`, so a new symbol never shows before
    /// its turn has begun.
    @State private var faces: Faces
    @State private var turns = 0

    private struct Faces: Equatable {
        var from: String
        var to: String
    }

    /// -1 as a turn starts, the old face square on; 0 at rest, the new
    /// one square on. The faces swap at -0.5, edge on.
    private struct Turn {
        var turn: Double = 0
        var scale: Double = 1
    }

    init(symbol: String) {
        self.symbol = symbol
        _faces = State(initialValue: Faces(from: symbol, to: symbol))
    }

    var body: some View {
        Group {
            if reduceMotion {
                ZStack {
                    glyph(faces.to)
                        .id(faces.to)
                        .transition(.opacity)
                }
                .animation(.easeInOut(duration: 0.2), value: faces)
            } else {
                KeyframeAnimator(initialValue: Turn(), trigger: turns) { value in
                    let showsNew = value.turn > -0.5
                    // Each face on its own half of the turn, so neither is
                    // ever seen from behind (mirrored).
                    let degrees = showsNew ? value.turn * 180 : (value.turn + 1) * 180
                    glyph(showsNew ? faces.to : faces.from)
                        .rotation3DEffect(.degrees(degrees), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                        .scaleEffect(value.scale)
                } keyframes: { _ in
                    KeyframeTrack(\.turn) {
                        MoveKeyframe(-1)
                        // Away, quickening to its edge...
                        CubicKeyframe(-0.5, duration: 0.13)
                        // ...and round, a touch past square, and back.
                        SpringKeyframe(0, duration: 0.55, spring: .init(response: 0.42, dampingRatio: 0.62))
                    }
                    KeyframeTrack(\.scale) {
                        MoveKeyframe(1)
                        CubicKeyframe(1.12, duration: 0.15)
                        SpringKeyframe(1, duration: 0.5, spring: .init(response: 0.38, dampingRatio: 0.7))
                    }
                }
            }
        }
        .onChange(of: symbol) { old, new in
            faces = Faces(from: old, to: new)
            turns += 1
        }
        .accessibilityHidden(true)
    }

    private func glyph(_ name: String) -> some View {
        Image(symbol: name)
            .font(.system(size: 42, weight: .semibold))
            .foregroundStyle(Color.starhashPrimaryText)
    }
}

/// The question before one of Buy's codes is deleted, as Activity asks
/// before a transaction goes: Don't Ask Again deletes and stops asking;
/// Settings, Ask Before Deleting, brings it back.
private struct DeleteCodeDialog: ViewModifier {
    @Binding var isPresented: Bool
    let asAlert: Bool
    let onDelete: () -> Void

    @AppStorage(Preferences.confirmDeletes) private var confirmDeletes: Bool

    func body(content: Content) -> some View {
        if asAlert {
            content.alert("Delete Code?", isPresented: $isPresented) { buttons } message: { message }
        } else {
            content.confirmationDialog("Delete Code?", isPresented: $isPresented, titleVisibility: .visible) {
                buttons
            } message: {
                message
            }
        }
    }

    @ViewBuilder
    private var buttons: some View {
        Button("Delete", role: .destructive, action: onDelete)
        Button("Delete, Don't Ask Again", role: .destructive) {
            confirmDeletes = false
            onDelete()
        }
        Button("Cancel", role: .cancel) {}
    }

    private var message: Text { Text("It is removed from Buy.") }
}

extension View {
    /// Asks before deleting a code while `isPresented`: a dialog by the
    /// list, or a centred alert (`asAlert`) over the editor.
    fileprivate func deleteCodeDialog(
        isPresented: Binding<Bool>,
        asAlert: Bool = false,
        onDelete: @escaping () -> Void
    ) -> some View {
        modifier(DeleteCodeDialog(isPresented: isPresented, asAlert: asAlert, onDelete: onDelete))
    }
}

/// Where the finger is in the pinned grid while a tile is dragged.
@MainActor @Observable
final class PinnedDrag {
    var point: CGPoint = .zero
}

/// The tile under the finger, lifted a little, over the grid: the only
/// view that reads where the finger is.
private struct LiftedPinnedTile: View {
    let shortcut: USSDShortcut
    let size: CGSize
    let drag: PinnedDrag
    let grabOffset: CGSize

    var body: some View {
        PinnedTileFace(shortcut: shortcut)
            .frame(width: size.width, height: size.height)
            .scaleEffect(1.07)
            .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
            .position(x: drag.point.x - grabOffset.width, y: drag.point.y - grabOffset.height)
            .allowsHitTesting(false)
    }
}
