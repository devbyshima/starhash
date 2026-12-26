import SwiftUI

/// The frame every onboarding screen shares: the words at the top, a stage
/// in the middle that can be played with, and the buttons at the foot, all
/// in the same places so only the stage changes from one screen to the next.
/// Nothing behind them but the page.
///
/// The words are set as the owner's reference sets them, in two ways. A
/// screen that shows StarHash at work (no `line`) says one thing, large, on
/// two lines with a full stop, low enough to sit just over its stage. A
/// screen that asks for something has a one-line title, higher and a little
/// smaller, with one quiet line under it.
///
/// The stage takes whatever the words and the buttons leave. In a short
/// window (the keyboard up on a small iPhone) the line and the stage step
/// aside, so what is being typed and Continue always fit.
struct OnboardingPage<Stage: View, Actions: View>: View {
    let title: String
    var line: String?
    /// Off while a screen plays itself in: the words and the buttons wait.
    var showsWords = true
    /// The buttons, where they wait longer than the words.
    var showsActions: Bool?
    /// The words take over from a screen that is leaving, and wait for it;
    /// words changing on the same screen do not.
    var wordsDelay = OnboardingTiming.enterDelay
    /// The stage stays, smaller, over a small iPhone's keyboard, as what is
    /// typed is seen on it; any other goes.
    var keepsStage = false
    @ViewBuilder var stage: Stage
    @ViewBuilder var actions: Actions

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var height: CGFloat = .infinity
    @State private var stageHeight: CGFloat = .infinity
    private var isShort: Bool { height < OnboardingMetrics.shortHeight }

    var body: some View {
        VStack(spacing: 0) {
            words
                .onboardingPassing(comesIn: false)
                .padding(.top, topSpace)
            if isShort, !keepsStage {
                Spacer(minLength: 12)
            } else {
                stage
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { stageHeight = $0 }
                    // Large text can leave it too little to be seen in.
                    .opacity(stageHeight < OnboardingMetrics.leastStageHeight ? 0 : 1)
                    .onboardingPassing()
            }
            VStack(spacing: 12) { actions }
                .padding(.horizontal, OnboardingMetrics.horizontalPadding)
                .padding(.bottom, 10)
                .opacity(showsActions ?? showsWords ? 1 : 0)
                .allowsHitTesting(showsActions ?? showsWords)
                .modifier(OnboardingPassingButtons())
        }
        .starhashReadableWidth(StarHashMetrics.narrowReadableWidth)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .animation(.smooth(duration: 0.3), value: isShort)
    }

    /// The title alone, over a stage that shows StarHash at work.
    private var isStatement: Bool { line == nil }

    /// Over the words, less on a small iPhone.
    private var topSpace: CGFloat {
        if isShort { return 8 }
        return isStatement ? min(max((height - 600) / 2, 14), 92) : min(max((height - 600) / 4, 12), 44)
    }

    /// Always laid out, so the stage stays put as the words come in.
    private var words: some View {
        ZStack(alignment: .top) {
            wordsStack(Text(catalog: title), line.map { Text(catalog: $0) })
                .hidden()
            if showsWords {
                wordsStack(
                    RevealText(title, delay: wordsDelay),
                    line.map { RevealText($0, startIndex: RevealText.wordCount(title), delay: wordsDelay) }
                )
                .id(title)
                // They come in by themselves.
                .transition(.asymmetric(insertion: .identity, removal: .onboardingLeaving))
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, OnboardingMetrics.horizontalPadding)
    }

    private func wordsStack(_ title: some View, _ line: (some View)?) -> some View {
        VStack(spacing: 10) {
            title
                .starhashFont(isStatement ? 32 : 28, weight: .bold, relativeTo: .title)
                .foregroundStyle(Color.starhashPrimaryText)
                .lineLimit(isStatement || dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            if let line, !isShort {
                line
                    .starhashFont(15, weight: .medium, relativeTo: .subheadline)
                    .foregroundStyle(Color.starhashSecondaryText)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                    .minimumScaleFactor(0.7)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
        }
    }
}

// MARK: - From one screen to the next

/// One pace for everything that changes: the words, what is under them and
/// whole screens. The old goes as soon as it is asked to, and the next is on
/// its way up before it has gone, so the page is never empty and never holds
/// both.
enum OnboardingTiming {
    static let exit = 0.27
    static let enterDelay = 0.2
    static let enter = RevealTiming.duration

    static let exitCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.35, y: 0), endControlPoint: UnitPoint(x: 0.75, y: 0.7))
    static let enterCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.22, y: 1), endControlPoint: UnitPoint(x: 0.36, y: 1))
}

/// Up into a blur as it goes, and up out of one as it comes.
private struct OnboardingBlur: ViewModifier {
    /// -1 not here yet, 0 here, 1 gone.
    let place: CGFloat

    func body(content: Content) -> some View {
        content
            .opacity(1 - abs(place))
            .offset(y: place < 0 ? -place * RevealTiming.rise : -place * RevealTiming.exitRise)
            .blur(radius: abs(place) * (place < 0 ? RevealTiming.blur : RevealTiming.exitBlur))
    }
}

extension AnyTransition {
    static var onboardingLeaving: AnyTransition {
        .modifier(active: OnboardingBlur(place: 1), identity: OnboardingBlur(place: 0))
            .animation(.timingCurve(OnboardingTiming.exitCurve, duration: OnboardingTiming.exit))
    }

    /// One thing on the stage for the next, at the words' pace.
    static var onboardingChange: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: OnboardingBlur(place: -1), identity: OnboardingBlur(place: 0))
                .animation(.timingCurve(OnboardingTiming.enterCurve, duration: OnboardingTiming.enter).delay(OnboardingTiming.enterDelay)),
            removal: .onboardingLeaving
        )
    }
}

/// One `OnboardingPage` giving way to the next. The words and the stage leave
/// up into a blur and the next ones rise out of one, while Continue, which is
/// in the same place on both, never goes: a button that faded out and in
/// again at every step would be the one thing that flickers. So the page is
/// told how far along it is, and each part does its own.
struct OnboardingPassage: ViewModifier {
    let isLeaving: Bool
    /// It opens on this one: nothing leaves before it.
    let isFirst: Bool

    @State private var hasCome = false
    @State private var hasGone = false

    static let duration = OnboardingTiming.enterDelay + OnboardingTiming.enter

    func body(content: Content) -> some View {
        content
            .modifier(OnboardingPassageProgress(leaving: hasGone ? 1 : 0, entering: hasCome || isFirst ? 1 : 0))
            .allowsHitTesting(!isLeaving)
            .onAppear {
                withAnimation(.linear(duration: Self.duration)) { hasCome = true }
            }
            .onChange(of: isLeaving) {
                withAnimation(.linear(duration: OnboardingTiming.exit)) { hasGone = isLeaving }
            }
    }
}

/// Both in even time: 0 as it stands and 1 gone, 0 not yet here and 1 as it
/// stands.
struct OnboardingProgress: Equatable {
    var leaving = 0.0
    var entering = 1.0
}

extension EnvironmentValues {
    @Entry fileprivate(set) var onboardingProgress = OnboardingProgress()
}

private struct OnboardingPassageProgress: ViewModifier, Animatable {
    var leaving: Double
    var entering: Double

    nonisolated var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(leaving, entering) }
        set { (leaving, entering) = (newValue.first, newValue.second) }
    }

    func body(content: Content) -> some View {
        content.environment(\.onboardingProgress, OnboardingProgress(leaving: leaving, entering: entering))
    }
}

extension View {
    /// Leaves and comes in with its screen, as the words do. The words come
    /// in by themselves (`RevealText`).
    func onboardingPassing(comesIn: Bool = true) -> some View {
        modifier(OnboardingPassing(comesIn: comesIn))
    }
}

private struct OnboardingPassing: ViewModifier {
    let comesIn: Bool

    @Environment(\.onboardingProgress) private var progress
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let time = progress.entering * OnboardingPassage.duration - OnboardingTiming.enterDelay
        let here = comesIn ? OnboardingTiming.enterCurve.value(at: min(max(time / OnboardingTiming.enter, 0), 1)) : 1
        let gone = OnboardingTiming.exitCurve.value(at: progress.leaving)
        content
            .opacity(here * (1 - gone))
            .offset(y: reduceMotion ? 0 : RevealTiming.rise * (1 - here) - RevealTiming.exitRise * gone)
            .blur(radius: reduceMotion ? 0 : RevealTiming.blur * (1 - here) + RevealTiming.exitBlur * gone)
    }
}

/// The buttons at the foot: the next screen's come up over the last one's
/// while those are still there, so what is the same on both stays.
private struct OnboardingPassingButtons: ViewModifier {
    @Environment(\.onboardingProgress) private var progress

    func body(content: Content) -> some View {
        let time = progress.entering * OnboardingPassage.duration
        content
            // Once the press on the old one has sprung back.
            .opacity(min(max((time - 0.08) / 0.1, 0), 1))
            .opacity(1 - min(max((progress.leaving - 0.65) / 0.35, 0), 1))
    }
}

enum OnboardingMetrics {
    /// The side margin of the words and the buttons, so Continue never
    /// moves.
    static let horizontalPadding: CGFloat = 30
    /// The stage's own margin, and its widest.
    static let stagePadding: CGFloat = 20
    static let stageWidth: CGFloat = 400
    /// Below this the line and the stage step aside.
    static let shortHeight: CGFloat = 480
    /// The least a stage is drawn in.
    static let leastStageHeight: CGFloat = 88
    static let cardRadius: CGFloat = 22
}

extension View {
    /// What sits on onboarding's stages: clear Liquid Glass floating over
    /// the page, with the soft lift that parts it from the white one, or the
    /// accent once it is the one chosen. `interactive` for what can be
    /// pressed. The buttons (Continue, the faces, the carriers) keep their
    /// own fills.
    func onboardingGlass(in shape: some InsettableShape, isChosen: Bool = false, interactive: Bool = false) -> some View {
        background { shape.fill(.starhashAccentLit).opacity(isChosen ? 1 : 0) }
            .starhashGlass(in: shape, interactive: interactive, tint: .clear)
            .onboardingLift(in: shape)
    }

    /// The shadow under what floats over the page, in light mode. `lean`
    /// moves it as the light would, under a card that is tilted.
    func onboardingLift(in shape: some InsettableShape, lean: CGSize = .zero) -> some View {
        background { OnboardingLift(shape: shape, lean: lean) }
    }

    /// The same in the corners every card on a stage has.
    func onboardingGlassCard(interactive: Bool = false) -> some View {
        onboardingGlass(in: RoundedRectangle(cornerRadius: OnboardingMetrics.cardRadius, style: .continuous), interactive: interactive)
    }
}

/// Three soft shadows as one: a hairline where the card meets the light, a
/// near one, and a wide one far below. The further one falls the narrower it
/// starts and the more it is blurred, so the shade is under the card and
/// never a grey halo round it. Nothing is drawn behind the card itself,
/// which would grey the glass from inside.
private struct OnboardingLift<S: InsettableShape>: View {
    let shape: S
    let lean: CGSize

    var body: some View {
        ZStack {
            layer(inset: 0, opacity: 0.4, blur: 1, drop: 0.5)
            layer(inset: 8, opacity: 0.4, blur: 9, drop: 10)
            layer(inset: 22, opacity: 1, blur: 26, drop: 32)
            // The page's colour, so its own soft edge never shows.
            shape.fill(Color.starhashBackground).blendMode(.destinationOut)
        }
        .compositingGroup()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func layer(inset: CGFloat, opacity: Double, blur: CGFloat, drop: CGFloat) -> some View {
        // Further off, further moved.
        let reach = drop / 32
        return shape.inset(by: inset)
            .fill(Color.starhashBackground.shadow(.drop(
                color: .floatingShadow.opacity(opacity), radius: blur,
                x: lean.width * reach, y: drop + lean.height * reach
            )))
    }
}

/// A card on the stage that gives under the finger: it shrinks a little and
/// springs back, with a light tap as it goes down. Everything drawn on a
/// stage takes it, so whatever is touched answers.
struct OnboardingCardStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.965 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.8 : 1)
            .animation(configuration.isPressed ? .easeOut(duration: 0.12) : .spring(duration: 0.4, bounce: 0.45), value: configuration.isPressed)
            .starhashPressHaptic(configuration.isPressed, weight: .light)
    }
}

extension ButtonStyle where Self == OnboardingCardStyle {
    static var onboardingCard: OnboardingCardStyle { OnboardingCardStyle() }
}

/// A wait between two things a stage does by itself; it ends with its task.
func onboardingPause(_ seconds: Double) async throws {
    try await Task.sleep(for: .seconds(seconds))
}

/// What onboarding's stages play as things happen on them, beyond the
/// presses the button styles already do: a key as the amount and the code
/// type themselves, a tick as a finger passes from one thing to the next,
/// a thud as something lands and the system's success as a payment is
/// confirmed. The generators are kept and warmed up, so a run of keys is
/// even and on time.
@MainActor
final class OnboardingHaptics {
    static let shared = OnboardingHaptics()

    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let selection = UISelectionFeedbackGenerator()
    private let notice = UINotificationFeedbackGenerator()

    private init() {}

    func prepare() {
        rigid.prepare()
        soft.prepare()
        selection.prepare()
        notice.prepare()
    }

    /// A key typed: small and crisp. The code's many characters are fainter
    /// than the amount's few.
    func key(_ intensity: CGFloat = 0.5) {
        rigid.impactOccurred(intensity: intensity)
        rigid.prepare()
    }

    /// From one thing to the next under a moving finger.
    func tick() {
        selection.selectionChanged()
        selection.prepare()
    }

    /// Something arriving with weight: a person, a message, a card let go.
    func land(_ intensity: CGFloat = 0.8) {
        soft.impactOccurred(intensity: intensity)
        soft.prepare()
    }

    /// A payment confirmed, a permission given.
    func success() {
        notice.notificationOccurred(.success)
        notice.prepare()
    }
}

/// "Allowed", under a permission screen's stage for a moment once iOS says
/// yes, before the next screen: clear glass, as every pill, with the words
/// and the tick in the confirmed green.
struct OnboardingAllowedPill: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(symbol: "checkmark")
                .font(.system(size: 12, weight: .bold))
            Text("Allowed")
                .starhashFont(14, weight: .semibold, relativeTo: .footnote)
        }
        .foregroundStyle(Color.starhashConfirmed)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .onboardingGlass(in: Capsule())
        .transition(.scale(scale: 0.7).combined(with: .opacity))
        .accessibilityElement(children: .combine)
    }
}

/// A screen that says why StarHash asks for something, with the thing it is
/// for playing on its stage. One button, Continue, which opens the system's
/// prompt (Apple allows no way past it here); a yes shows for a moment
/// before the next screen, a no just moves on.
struct OnboardingPermissionPage<Stage: View>: View {
    let title: String
    let line: String
    /// Asks iOS; whether it was allowed.
    let ask: () async -> Bool
    /// What a yes lets the stage show. True when there is something new to
    /// see, and the page then waits for Continue.
    var onAllowed: () async -> Bool = { false }
    let onDone: () -> Void
    @ViewBuilder var stage: Stage

    @State private var asking = false
    @State private var allowed = false
    @State private var isDone = false

    var body: some View {
        OnboardingPage(title: title, line: line) {
            // The whole space, so the pill comes under what is drawn there
            // and not over it.
            stage
                .frame(maxHeight: .infinity)
                .overlay(alignment: .bottom) {
                    if allowed { OnboardingAllowedPill().padding(.bottom, 14) }
                }
        } actions: {
            Button("Continue", action: request)
                .buttonStyle(.starhashPrimaryGlowing)
        }
    }

    private func request() {
        guard !allowed else { return finish() }
        guard !asking else { return }
        asking = true
        Task {
            guard await ask() else { return finish() }
            OnboardingHaptics.shared.success()
            withAnimation(.spring(duration: 0.4, bounce: 0.35)) { allowed = true }
            AccessibilityNotification.Announcement(String(starhash: "Allowed")).post()
            guard await !onAllowed() else { return }
            try? await Task.sleep(for: .seconds(0.9))
            finish()
        }
    }

    private func finish() {
        guard !isDone else { return }
        isDone = true
        onDone()
    }
}
