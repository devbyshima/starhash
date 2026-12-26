import StarHashKit
import SwiftUI

/// What StarHash does besides paying, each a piece of the app as it looks
/// and works there. Shops near you and reminders are shown by their own
/// permissions, which come after.
enum Benefit: Int, CaseIterable, Identifiable {
    // In the order they are shown, down the wall from side to side, so none
    // comes in over the words.
    case kept, spent, scan, codes, ask

    var id: Self { self }

    var next: Benefit? { Benefit(rawValue: rawValue + 1) }
    var previous: Benefit? { Benefit(rawValue: rawValue - 1) }

    /// Said over it.
    var title: String {
        switch self {
        case .kept: "Every payment,\nkept for you."
        case .spent: "See where\nyour money goes."
        case .codes: "Codes you dial,\none tap away."
        case .scan: "Scan a code,\nand pay."
        case .ask: "Ask for money,\nand see it paid."
        }
    }

    /// How long it is looked at before the next: what happens on it, and a
    /// moment more.
    fileprivate var hold: Double {
        switch self {
        case .kept: 4.6
        case .spent: 3.6
        case .codes: 3.4
        case .scan: 4.8
        case .ask: 3.8
        }
    }
}

// MARK: - The wall

/// Everything else StarHash does, as it looks in the app: its own rows,
/// ring, codes, scanner and requests, all on one wall. The wall is seen
/// whole first, then closer, one piece at a time, moving from each to the
/// one beside it, and each comes alive as it is reached.
///
/// It goes on by itself until it is touched. A swipe goes to the next or
/// back, and a tap on a piece of the whole wall goes straight to it. With
/// Reduce Motion they take each other's place instead, on Continue only.
struct BenefitWall: View {
    @Binding var focus: Benefit?
    /// When it last went on by itself.
    @Binding var wentOn: Date
    let story: StoryPayment
    /// Call pressed on one of them.
    let onCall: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// How many pieces have been put up.
    @State private var arrived = 0
    /// Touched, so it is the owner who moves it.
    @State private var isHeld = false
    @GestureState private var pull: CGFloat = 0

    private struct Stop: Equatable {
        let focus: Benefit?
        let isHeld: Bool
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = WallLayout(width: proxy.size.width)
            let view = layout.view(of: focus, in: proxy.size)
            ZStack(alignment: .topLeading) {
                ForEach(Benefit.allCases) { benefit in
                    piece(benefit, in: layout.frame(benefit))
                }
            }
            .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
            .scaleEffect(view.scale, anchor: .topLeading)
            .offset(x: view.origin.x + pull, y: view.origin.y)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .transaction(value: focus) { if reduceMotion { $0.animation = nil } }
        }
        .dynamicTypeSize(.large)
        .contentShape(Rectangle())
        .highPriorityGesture(swipe, including: focus == nil ? .subviews : .all)
        .simultaneousGesture(TapGesture().onEnded { if focus != nil { isHeld = true } })
        // Paying what was scanned, from the foot of the screen.
        .onChange(of: story.scanCalling) { if story.scanCalling != nil { isHeld = true } }
        .task { try? await putUp() }
        .task(id: Stop(focus: focus, isHeld: isHeld)) { try? await goOn() }
    }

    private func piece(_ benefit: Benefit, in frame: CGRect) -> some View {
        let isSeen = focus == nil || focus == benefit
        let hasCome = reduceMotion || arrived > benefit.rawValue
        return BenefitPiece(benefit: benefit, isPlaying: focus == benefit, story: story, onCall: onCall)
            .frame(width: frame.width, height: frame.height)
            .allowsHitTesting(focus == benefit)
            // (Not `accessibilityHidden`, whose false would show what is hidden
            // inside.)
            .accessibilityElement(children: focus == benefit ? .contain : .ignore)
            .accessibilityLabel(focus == nil ? Text(catalog: benefit.title) : Text(verbatim: ""))
            .accessibilityAddTraits(focus == nil ? .isButton : [])
            .accessibilityAction { if focus == nil { go(to: benefit) } }
            .overlay {
                if focus == nil {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { go(to: benefit) }
                        .accessibilityHidden(true)
                }
            }
            // Gone before it crosses the words, and here once clear of them.
            .animation(fade(isSeen)) { piece in
                piece
                    .opacity(isSeen ? 1 : 0)
                    .blur(radius: isSeen || reduceMotion ? 0 : 7)
            }
            .scaleEffect(hasCome ? 1 : 0.9)
            .offset(y: hasCome ? 0 : 110)
            .blur(radius: hasCome ? 0 : 10)
            .opacity(hasCome ? 1 : 0)
            .offset(x: frame.minX, y: frame.minY)
            .zIndex(focus == benefit ? 1 : 0)
    }

    private func fade(_ isIn: Bool) -> Animation? {
        guard !reduceMotion else { return isIn ? .easeInOut(duration: 0.25) : nil }
        return isIn ? .easeOut(duration: 0.4).delay(0.2) : .easeOut(duration: 0.26)
    }

    // MARK: Moving

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 18)
            .updating($pull) { value, pull, transaction in
                transaction.animation = .interactiveSpring
                pull = reduceMotion ? 0 : 90 * tanh(value.translation.width / 160)
            }
            .onEnded { value in
                let way = value.predictedEndTranslation.width
                isHeld = true
                guard let focus, abs(way) > 70, abs(way) > abs(value.predictedEndTranslation.height) else { return }
                if way < 0 {
                    if let next = focus.next { go(to: next) }
                } else {
                    go(to: focus.previous)
                }
            }
    }

    private func go(to benefit: Benefit?) {
        OnboardingHaptics.shared.key(0.5)
        withAnimation(Self.move(reduceMotion: reduceMotion)) { focus = benefit }
    }

    /// From one piece to the next, or in from the whole wall.
    static func move(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.25) : .timingCurve(0.6, 0, 0.15, 1, duration: 0.85)
    }

    /// One piece after another, quicker as it goes on.
    private func putUp() async throws {
        guard arrived == 0, !reduceMotion else { return }
        let haptics = OnboardingHaptics.shared
        // The words first, then what they are about.
        try await onboardingPause(0.45)
        for (index, benefit) in Benefit.allCases.enumerated() {
            withAnimation(.spring(duration: 0.6, bounce: 0.16)) { arrived = benefit.rawValue + 1 }
            haptics.key(0.45 + 0.09 * CGFloat(index))
            try await onboardingPause(0.13 - 0.016 * Double(index))
        }
    }

    private func goOn() async throws {
        guard !isHeld, !reduceMotion, !voiceOver else { return }
        try await onboardingPause(focus?.hold ?? 3.4)
        guard let next = focus == nil ? Benefit.kept : focus?.next else { return }
        wentOn = .now
        go(to: next)
    }
}

/// Where each piece is on the wall, in the size it is seen up close, and
/// where the wall has to be for it to fill the stage.
private struct WallLayout {
    static let gap: CGFloat = 18
    /// Over Transactions, where its message comes in: empty until then, so
    /// it is not part of the wall seen whole.
    private static let messageHeight: CGFloat = 74

    let width: CGFloat

    /// Two columns, the shorter one half way down the other.
    private static let columns: [[Benefit]] = [[.kept, .scan, .ask], [.spent, .codes]]

    private static func height(_ benefit: Benefit) -> CGFloat {
        switch benefit {
        case .kept: 302
        case .spent: 412
        case .codes: 364
        case .scan: 400
        case .ask: 246
        }
    }

    private static func height(ofColumn index: Int) -> CGFloat {
        columns[index].map(height).reduce(0, +) + gap * CGFloat(columns[index].count - 1)
    }

    var size: CGSize {
        CGSize(width: width * 2 + Self.gap, height: max(Self.height(ofColumn: 0), Self.height(ofColumn: 1)))
    }

    func frame(_ benefit: Benefit) -> CGRect {
        let column = Self.columns.firstIndex { $0.contains(benefit) } ?? 0
        var y = column == 0 ? 0 : (size.height + Self.messageHeight - Self.height(ofColumn: column)) / 2
        for other in Self.columns[column] {
            if other == benefit { break }
            y += Self.height(other) + Self.gap
        }
        return CGRect(x: CGFloat(column) * (width + Self.gap), y: y, width: width, height: Self.height(benefit))
    }

    /// The whole wall in the stage, or one piece of it as large as it is in
    /// the app (less on a small iPhone).
    func view(of benefit: Benefit?, in stage: CGSize) -> (scale: CGFloat, origin: CGPoint) {
        let seen = benefit.map(frame) ?? CGRect(
            x: 0, y: Self.messageHeight, width: size.width, height: size.height - Self.messageHeight
        )
        let scale = min(1, stage.width / seen.width, stage.height / seen.height)
        return (scale, CGPoint(x: stage.width / 2 - seen.midX * scale, y: stage.height / 2 - seen.midY * scale))
    }
}

// MARK: - The pieces

/// One piece of the app, still until it is played.
private struct BenefitPiece: View {
    let benefit: Benefit
    let isPlaying: Bool
    let story: StoryPayment
    let onCall: () -> Void

    var body: some View {
        Group {
            switch benefit {
            case .kept: StoryKeptStage(story: story, isPlaying: isPlaying)
            case .spent: StorySpentStage(story: story, isPlaying: isPlaying)
            case .codes: BenefitCodesStage(isPlaying: isPlaying)
            case .scan:
                OnboardingScanStage(
                    isPlaying: isPlaying, isTurned: Bindable(story).isScanned,
                    calling: Bindable(story).scanCalling, onCall: onCall
                )
            case .ask: BenefitAskStage(isPlaying: isPlaying)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Requests, as Transactions lists them: one asked for a moment ago is paid
/// while it is looked at, and a tap on another has it paid too.
private struct BenefitAskStage: View {
    let isPlaying: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var requests = [
        MoneyRequest(direction: .sent, person: OnboardingSample.eric, amount: 5_000, note: String(starhash: "Lunch"), createdAt: .now),
        MoneyRequest(direction: .sent, person: OnboardingSample.ariane, amount: 5_000, note: String(starhash: "Lunch"), createdAt: .now),
        MoneyRequest(direction: .sent, person: OnboardingSample.grace, amount: 12_000, createdAt: .now),
    ]

    var body: some View {
        VStack(spacing: 0) {
            PickerBand(title: "Requests")
            ForEach(requests) { request in
                RequestRow(request: request, showsDivider: request.id != requests.last?.id) { pay(request.id) }
                    .contentTransition(.numericText())
            }
        }
        .padding(.bottom, 6)
        .clipShape(RoundedRectangle(cornerRadius: OnboardingMetrics.cardRadius, style: .continuous))
        .onboardingGlassCard()
        .task(id: isPlaying) {
            guard isPlaying else { return }
            try? await onboardingPause(1.6)
            guard !Task.isCancelled, let first = requests.first, first.status == .waiting else { return }
            pay(first.id)
        }
    }

    private func pay(_ id: UUID) {
        guard let index = requests.firstIndex(where: { $0.id == id }), requests[index].status == .waiting else { return }
        let old = requests[index]
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.3)) {
            requests[index] = MoneyRequest(
                id: old.id, direction: old.direction, person: old.person, amount: old.amount,
                note: old.note, createdAt: old.createdAt, status: .paid
            )
        }
        OnboardingHaptics.shared.success()
    }
}

/// Buy's pinned codes: a tap on one and the iPhone's prompt is up with it.
private struct BenefitCodesStage: View {
    let isPlaying: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dialling: USSDShortcut?

    var body: some View {
        LazyVGrid(columns: [GridItem(spacing: 12), GridItem()], spacing: 12) {
            ForEach(USSDShortcut.defaults.prefix(4)) { shortcut in
                Button { dial(shortcut) } label: {
                    PinnedTileFace(shortcut: shortcut)
                        .frame(height: 176)
                }
                .buttonStyle(.onboardingCard)
                .accessibilityLabel(shortcut.name)
            }
        }
        .onboardingNudge(isPlaying && dialling == nil)
        .opacity(dialling == nil ? 1 : 0.3)
        .blur(radius: dialling == nil ? 0 : 2)
        .allowsHitTesting(dialling == nil)
        .overlay {
            if let dialling {
                OnboardingCallPrompt(code: OnboardingCode(dialling.code), onCancel: { dial(nil) }, onCall: { dial(nil) })
                    .padding(.horizontal, 14)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.88).combined(with: .opacity))
            }
        }
    }

    private func dial(_ shortcut: USSDShortcut?) {
        if shortcut != nil { OnboardingHaptics.shared.land() }
        withAnimation(.onboardingPrompt(reduceMotion: reduceMotion)) { dialling = shortcut }
    }
}
