import StarHashKit
import SwiftUI

/// Onboarding as an answer to why StarHash exists, said a screen at a time.
/// It opens on the splash: the mark, where the launch splash leaves it, with
/// StarHash's name and Continue. Continue sends the mark up to be the star
/// of *182#.
/// First what it replaces, as it is on the owner's iPhone today: *182# on
/// the Phone app's keypad, Call, and the carrier's menus one over the
/// other. Then the reason: the payment as it is said, over the one code
/// StarHash dials for it, with every answer in it.
/// Then Pay, to try, with its own Pay in Continue's place, so there is one
/// button at a time and it is the one the app has there. Then that it is much more than that, with the rest of
/// the app on one wall, gone along piece by piece (`BenefitWall`). The
/// details and the permissions come after.
///
/// Call can be pressed, and presses itself if it is left. A tap anywhere
/// else skips to the reason. With Reduce Motion nothing plays: the menus
/// are there, answered, and Continue goes on.
///
/// One motion throughout: what is on the stage leaves with the words over
/// it and what comes next rises in with theirs (`onboardingChange`), and what
/// both have in common travels between them (the mark into the star that is
/// dialled, the answers into the code, the amount on to Pay).
struct OnboardingStory: View {
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// It waits for the launch splash to go.
    @Environment(\.splashActive) private var splashActive
    @State private var act = Act.splash
    /// Whether the splash has its words, and then its Continue.
    @State private var showsName = false
    @State private var showsContinue = false
    /// Where the splash's mark is, until it is the star that is dialled, and
    /// whether that has taken over from it.
    @State private var mark: StoryPart? = .mark
    @State private var isStar = false
    /// Turns the mark has been given.
    @State private var turns = 0.0
    /// When the button at the foot last came to mean something else.
    @State private var changed = Date.distantPast
    @GestureState private var payHeld = false
    @State private var story = StoryPayment()
    /// The piece of the wall being looked at, or all of it.
    @State private var focus: Benefit?
    /// When the wall last went on by itself.
    @State private var wentOn = Date.distantPast
    /// The amount between the reason and Pay: where it is headed.
    @State private var carried: StoryPart?
    @Namespace private var scene

    /// The splash, what StarHash replaces, why it exists, what it does about
    /// it, and all the rest it does.
    private enum Act { case splash, today, reason, pay, more }

    private var title: String {
        switch act {
        case .splash, .today: "Paying takes\nmenu after menu."
        case .reason: "StarHash exists\nto skip the menus."
        case .pay: "Pay in a\nfew taps."
        case .more: focus?.title ?? "But it's much\nmore than that."
        }
    }

    var body: some View {
        OnboardingPage(
            title: title,
            showsWords: act != .splash,
            // The iPhone's prompt has its own Cancel and Call.
            showsActions: act == .splash ? showsContinue : !isCalling
        ) {
            stage
                .frame(maxWidth: OnboardingMetrics.stageWidth, maxHeight: .infinity)
                .padding(.horizontal, OnboardingMetrics.stagePadding)
                // Clear of the title and Continue on a small iPhone.
                .padding(.vertical, 12)
        } actions: {
            Button(action: next) {
                ZStack {
                    // One word gone before the next, never both at once.
                    Text(catalog: isPayNext ? "Pay" : "Continue")
                        .id(isPayNext)
                        .transition(.asymmetric(
                            insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.12)),
                            removal: .opacity.animation(.easeOut(duration: 0.12))
                        ))
                }
            }
            .buttonStyle(.starhashPrimaryGlowing)
            // Held, Pay is as it is in the app.
            .overlay {
                if !reduceMotion { PayPressOverlay(isPressed: isPayNext && payHeld) }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 0).updating($payHeld) { _, held, _ in held = true }
            )
            .onboardingNudge(isPayNext && !story.input.isZero)
        }
        // So VoiceOver has Continue where it is, not all over the page.
        .accessibilityElement(children: .contain)
        .contentShape(Rectangle())
        .gesture(TapGesture().onEnded { if hasSettled { explain() } }, isEnabled: act == .today && !reduceMotion)
        .overlay { splash }
        .onChange(of: act) { changed = .now }
        .onChange(of: isPayNext) { changed = .now }
        .onChange(of: splashActive, initial: true) { _, active in
            if !active { begin() }
        }
    }

    private var stage: some View {
        ZStack {
            switch act {
            case .splash:
                Color.clear
            case .today, .reason:
                StoryMenusScene(isExplained: act == .reason, isStarHere: isStar || mark == nil, isAmountGone: carried != nil, scene: scene, onDone: explain)
                    // Out of the way before the amount comes past.
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: change, removal: .opacity.animation(.easeOut(duration: 0.16))))
            case .pay:
                StoryPayStage(story: story, scene: scene, awaitsAmount: carried != nil, onCall: goPastPay)
                    .transition(change)
            case .more:
                BenefitWall(focus: $focus, wentOn: $wentOn, story: story, onCall: goAlongWall)
                    .transition(change)
            }
            if let carried {
                carriedAmount(from: carried)
            }
        }
    }

    private var change: AnyTransition { reduceMotion ? .opacity : .onboardingChange }

    // MARK: The splash

    /// The mark in the middle of the whole screen, as the launch splash
    /// leaves it, moving up only as far as its words need.
    private var splash: some View {
        ZStack {
            VStack(spacing: 20) {
                Color.clear
                    .frame(width: SplashMetrics.markSize, height: SplashMetrics.markSize)
                    .matchedGeometryEffect(id: StoryPart.mark, in: scene, properties: .position)
                if act == .splash, showsName {
                    VStack(spacing: 8) {
                        RevealText("StarHash")
                            .starhashFont(40, weight: .bold, relativeTo: .largeTitle)
                            .foregroundStyle(Color.starhashPrimaryText)
                            .accessibilityAddTraits(.isHeader)
                        RevealText("Mobile money, without the menus.", startIndex: 2)
                            .starhashFont(17, weight: .medium, relativeTo: .body)
                            .foregroundStyle(Color.starhashSecondaryText)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, OnboardingMetrics.horizontalPadding)
                    .allowsHitTesting(false)
                    .transition(.asymmetric(insertion: .identity, removal: reduceMotion ? .opacity : .onboardingLeaving))
                }
            }
            if let mark {
                StarHashMark(size: SplashMetrics.markSize)
                    .rotationEffect(.degrees(360 * turns))
                    .scaleEffect(mark == .mark ? 1 : PhoneStar.markScale)
                    .contentShape(Circle())
                    // It gives a turn when it is touched.
                    .onTapGesture {
                        guard mark == .mark, !reduceMotion else { return }
                        OnboardingHaptics.shared.land()
                        withAnimation(.spring(duration: 0.9, bounce: 0.3)) { turns += 1 }
                    }
                    .opacity(isStar ? 0 : 1)
                    .matchedGeometryEffect(id: mark, in: scene, properties: .position, isSource: false)
                    // The name under it is read instead.
                    .accessibilityHidden(true)
                    .transition(reduceMotion ? .opacity : .identity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }

    /// What the button does has been there to be read: nothing pressed twice
    /// on one screen goes past the next.
    private var hasSettled: Bool { Date.now.timeIntervalSince(changed) > 0.8 }

    /// On Pay's keypad, and with a code scanned on the wall: the button at
    /// the foot is Pay's own.
    private var isPayNext: Bool {
        act == .pay && story.place == .keypad || isOnScan && story.isScanned
    }

    private var isOnScan: Bool { act == .more && focus == .scan }

    /// The iPhone's prompt is up.
    private var isCalling: Bool {
        act == .pay && story.calling != nil || isOnScan && story.scanCalling != nil
    }

    /// The amount alone, as it was said and then as large as Pay has it, where
    /// Pay's own takes over from it.
    private func carriedAmount(from place: StoryPart) -> some View {
        Text(Money.format(story.amount))
            .font(.starhashNumber(84, weight: .bold, relativeTo: .largeTitle))
            .foregroundStyle(Color.payPrimaryText)
            .fixedSize()
            .scaleEffect(place == .amount ? 1 : StoryPart.saidSize / 84)
            .matchedGeometryEffect(id: place, in: scene, properties: .position, isSource: false)
            .dynamicTypeSize(.large)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.identity)
    }

    // MARK: Going on

    private func begin() {
        OnboardingHaptics.shared.prepare()
        guard act == .splash, !showsName else { return }
        #if DEBUG
        // -onboardingStory menus|reason|pay|more|0...4: at the menus, at the
        // reason, at Pay, at the wall, or at a piece of it.
        if let start = DebugLaunch.value(after: "-onboardingStory") {
            story.begin()
            focus = Int(start).flatMap(Benefit.init(rawValue:))
            mark = nil
            return act = start == "menus" ? .today : start == "reason" ? .reason : start == "pay" ? .pay : .more
        }
        #endif
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(duration: 0.7, bounce: 0.12)) { showsName = true }
        Task {
            try? await onboardingPause(reduceMotion ? 0 : 0.35)
            withAnimation(.smooth(duration: 0.45)) { showsContinue = true }
        }
    }

    /// From the splash to the menus: its words leave, the mark shrinks up
    /// into the first thing dialled, and the keypad comes in round it.
    private func open() {
        guard !reduceMotion else {
            return withAnimation(.easeInOut(duration: 0.25)) { (act, mark) = (.today, nil) }
        }
        withAnimation(.spring(duration: StoryTiming.star, bounce: 0.08)) {
            act = .today
            mark = .star
            // A fifth of a turn or two: the star comes in as it left.
            turns += 0.4
        }
        Task {
            // One turns into the other over the last of the way.
            try? await onboardingPause(StoryTiming.star - 0.1)
            withAnimation(.easeInOut(duration: 0.16)) { isStar = true } completion: { mark = nil }
        }
    }

    /// From the menus to the reason, however the menus were left.
    private func explain() {
        guard act == .today else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(duration: 0.6, bounce: 0.14)) { act = .reason }
    }

    private func next() {
        guard hasSettled else { return }
        switch act {
        case .splash: if showsContinue { open() }
        case .today: explain()
        case .reason: pay()
        case .pay: isPayNext ? story.pay(reduceMotion: reduceMotion) : goPastPay()
        case .more: isPayNext ? story.payScanned(reduceMotion: reduceMotion) : goAlongWall()
        }
    }

    /// Along the wall, and on from its last piece.
    private func goAlongWall() {
        // Pressed just as it went on by itself: what was asked for is on its
        // way, and is not to be passed over.
        guard Date.now.timeIntervalSince(wentOn) > 0.6 else { return }
        guard let following = focus.map(\.next) ?? .kept else { return onContinue() }
        withAnimation(BenefitWall.move(reduceMotion: reduceMotion)) { focus = following }
    }

    private func goPastPay() {
        guard act == .pay else { return }
        story.make()
        withAnimation(.smooth(duration: 0.45)) { act = .more }
    }

    /// On to Pay, the amount going ahead to be its own.
    private func pay() {
        story.begin()
        guard !reduceMotion else {
            return withAnimation(.easeInOut(duration: 0.25)) { act = .pay }
        }
        carried = .said
        // Drawn over the one that was there before it sets off.
        Task {
            try? await onboardingPause(0.02)
            withAnimation(.spring(duration: 0.7, bounce: 0.1)) {
                act = .pay
                carried = .amount
            } completion: {
                carried = nil
            }
        }
    }
}
