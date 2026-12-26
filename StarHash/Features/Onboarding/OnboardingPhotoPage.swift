import StarHashKit
import SwiftUI

/// Onboarding's photo step, after the number: the owner's photo, shown to
/// whoever scans their code. A tap on it picks one from the library;
/// Continue moves on with or without it, as the number step does, and
/// Profile can add or change it later.
///
/// It sits on a card with their name and number, the owner as others see
/// them, which leans after a finger and springs back.
struct OnboardingPhotoPage: View {
    let onDone: () -> Void

    @Environment(Owner.self) private var owner
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How far the finger has pulled the card.
    @State private var pull = CGSize.zero

    var body: some View {
        OnboardingPage(
            title: "Add your photo",
            line: "People who scan your code see it."
        ) {
            card
                .rotation3DEffect(.degrees(lean(pull.width)), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                .rotation3DEffect(.degrees(-lean(pull.height)), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
                .offset(x: pull.width * 0.12, y: pull.height * 0.12)
                .simultaneousGesture(leaning, including: reduceMotion ? .subviews : .all)
        } actions: {
            Button("Continue", action: onDone)
                .buttonStyle(.starhashPrimaryGlowing)
        }
        .sensoryFeedback(.success, trigger: ProfilePhoto.shared.image) { _, image in image != nil }
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: 34, style: .continuous)
        return VStack(spacing: 0) {
            ProfilePhotoPicker(size: 132)
                .padding(.bottom, 18)
            Text(verbatim: owner.name.isEmpty ? String(starhash: "Your name") : owner.name)
                .starhashFont(22, weight: .bold, relativeTo: .title2)
                .foregroundStyle(owner.name.isEmpty ? Color.starhashTertiaryText : Color.starhashPrimaryText)
            Text(verbatim: owner.defaultSIM?.formattedDestination ?? String(starhash: "Your number"))
                .starhashFont(16, relativeTo: .callout)
                .foregroundStyle(Color.starhashSecondaryText)
                .padding(.top, 4)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 24)
        .padding(.top, 34)
        .padding(.bottom, 26)
        .frame(width: 252)
        .overlay(alignment: .topTrailing) {
            StarHashMarkShape()
                .fill(Color.starhashMarkGlyph)
                .frame(width: 20, height: 20)
                .padding(18)
                .accessibilityHidden(true)
        }
        .starhashGlass(in: shape, tint: .clear)
        .onboardingLift(in: shape, lean: CGSize(width: -pull.width * 0.1, height: -pull.height * 0.08))
    }

    /// Degrees for a pull, less and less the further it goes.
    private func lean(_ distance: CGFloat) -> Double {
        16 * tanh(Double(distance) / 120)
    }

    private var leaning: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                if pull == .zero { OnboardingHaptics.shared.key(0.4) }
                withAnimation(.interactiveSpring) { pull = value.translation }
            }
            .onEnded { _ in
                OnboardingHaptics.shared.land(0.6)
                withAnimation(.spring(duration: 0.6, bounce: 0.5)) { pull = .zero }
            }
    }
}
