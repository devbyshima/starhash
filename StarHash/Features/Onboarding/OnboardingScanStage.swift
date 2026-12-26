import StarHashKit
import SwiftUI

/// The scanner, and on its back whoever was scanned, on their keypad's top
/// with the amount their code asks for. The card turns over as the code is
/// found, and a tap turns it back to scan again. Pay for it is the button at
/// the foot of the screen (`OnboardingStory`), as on Pay.
struct OnboardingScanStage: View {
    let isPlaying: Bool
    @Binding var isTurned: Bool
    @Binding var calling: Recipient?
    let onCall: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var amount = 0
    @State private var run = 0

    var body: some View {
        ScanFlip(angle: isTurned ? 180 : 0) {
            ScanViewfinder(isPlaying: isPlaying && !isTurned, run: run) { turn(true) }
        } back: {
            back
        }
        .onChange(of: isPlaying) {
            if !isPlaying { withAnimation(.easeOut(duration: 0.2)) { calling = nil } }
        }
    }

    private var back: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                PayRecipientHeading(recipient: OnboardingSample.mama)
                HStack {
                    StarHashCircleButton("xmark", label: String(starhash: "Remove \(OnboardingSample.mama.shownName)")) { turn(false) }
                    Spacer()
                }
            }
            .padding(.top, 20)
            Spacer(minLength: 0)
            PayAmountDisplay(amount: amount, size: 84)
                .frame(maxHeight: 130)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 20)
        .frame(maxHeight: .infinity)
        .onboardingPrompt(calling: $calling, amount: OnboardingSample.amount, onCall: onCall)
        .modifier(ScanFace())
    }

    private func turn(_ over: Bool) {
        if !over { run += 1 }
        amount = 0
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(duration: 0.7, bounce: 0.2)) { isTurned = over }
        guard over else { return }
        Task {
            try? await onboardingPause(0.35)
            withAnimation(.snappy(duration: 0.4)) { amount = OnboardingSample.amount }
            OnboardingHaptics.shared.key(0.8)
        }
    }
}

/// Pay's scanner on a card: a StarHash code comes into the square and into
/// focus, and the corners close on it.
private struct ScanViewfinder: View {
    let isPlaying: Bool
    /// Bumped to scan again.
    let run: Int
    let onFound: () -> Void

    private enum Aim { case away, near, held }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var aim = Aim.away
    @State private var isFound = false
    @State private var code: UIImage?

    /// The first code is in the square already: the scanner is seen before
    /// it is played.
    private var startsHeld: Bool { run == 0 }

    var body: some View {
        ZStack {
            Color.black
            if let code {
                Image(uiImage: code)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 184, height: 184)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .rotation3DEffect(.degrees(aim == .away ? 26 : aim == .near ? 8 : 0), axis: (x: 1, y: 0.4, z: 0), perspective: 0.6)
                    .rotationEffect(.degrees(aim == .away ? -18 : aim == .near ? 4 : 0))
                    .scaleEffect(aim == .away ? 0.66 : aim == .near ? 0.92 : 1)
                    .offset(x: aim == .away ? 78 : aim == .near ? -10 : 0, y: aim == .away ? -150 : aim == .near ? 8 : 0)
                    .blur(radius: aim == .away ? 8 : aim == .near ? 2.5 : 0)
                    .offset(y: -26)
            }
            ViewfinderCorners()
                .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                .frame(width: 244, height: 244)
                .scaleEffect(isFound ? 0.9 : 1)
                .offset(y: -26)
            Text("Scan to pay")
                .font(.starhashFixed(20, weight: .bold))
                .foregroundStyle(.white)
                .offset(y: 138)
        }
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        // Its edge on the dark page, which is nearly as black.
        .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        .onboardingLift(in: RoundedRectangle(cornerRadius: 34, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel("Scan to pay")
        .task {
            // Off the main thread: it is drawn while the cards are dealt.
            let link = PaymentQR.link(for: OnboardingSample.mama, amount: OnboardingSample.amount).absoluteString
            code = await Task.detached { QRCodeImage.image(for: link, side: 600) }.value
        }
        .task(id: "\(isPlaying) \(run)") {
            aim = reduceMotion || startsHeld ? .held : .away
            isFound = false
            if isPlaying { try? await play() }
        }
    }

    private func play() async throws {
        let haptics = OnboardingHaptics.shared
        try await onboardingPause(startsHeld ? 1.1 : 0.5)
        if !reduceMotion, !startsHeld {
            // A hand finding it: most of the way, then onto it.
            withAnimation(.timingCurve(0.77, 0, 0.175, 1, duration: 0.8)) { aim = .near }
            try await onboardingPause(0.75)
            withAnimation(.smooth(duration: 0.4)) { aim = .held }
            haptics.tick()
            try await onboardingPause(0.45)
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { isFound = true }
        haptics.success()
        try await onboardingPause(0.5)
        onFound()
    }
}

// MARK: - The card

/// A card's face: paper, so it can turn and tilt as one, with the glass on
/// what floats over it (the prompt, the message, the round buttons).
private struct ScanFace: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)
        content
            .starhashContainerSurface()
            .clipShape(shape)
            .background {
                shape
                    .fill(colorScheme == .dark ? Color.starhashCard : Color.starhashBackground)
                    .onboardingLift(in: shape)
            }
            .overlay(shape.strokeBorder(Color.starhashPrimaryText.opacity(0.08), lineWidth: 0.5))
    }
}

/// A card with two sides, only the one that is facing up being drawn: they
/// change over as the card stands on its edge.
private struct ScanFlip<Front: View, Back: View>: View, Animatable {
    var angle: Double
    @ViewBuilder var front: Front
    @ViewBuilder var back: Back

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let isOver = abs(angle) > 90
        ZStack {
            front
                .opacity(isOver ? 0 : 1)
                .allowsHitTesting(!isOver)
                .accessibilityHidden(isOver)
            back
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                .opacity(isOver ? 1 : 0)
                .allowsHitTesting(isOver)
                .accessibilityHidden(!isOver)
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
    }
}
