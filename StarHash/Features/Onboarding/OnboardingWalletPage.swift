import StarHashKit
import SwiftUI

/// Onboarding's question about the owner's wallet: MTN MoMo or Airtel
/// Money. It decides the codes StarHash dials and what Pay shows. (Their
/// number is asked for next, for their own QR code only: dialling never
/// needs it, since the call goes out from the SIM in the phone.)
///
/// Two cards, grey until one is chosen: its logo takes its colour, the card
/// fills with the accent, a ring in the carrier's colour runs out from it,
/// and the balance code under them, on glass, is written again for that
/// carrier.
///
/// Also shown on its own, to an install that finished onboarding before
/// this page existed.
struct OnboardingWalletPage: View {
    let onDone: () -> Void

    @Environment(Owner.self) private var owner
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var choice: Recipient.Network?
    /// Bumped by each choice, for its ring.
    @State private var rings = 0

    var body: some View {
        OnboardingPage(title: "Choose your carrier", line: "Your PIN only goes to your carrier.") {
            VStack(spacing: 22) {
                HStack(spacing: 14) {
                    ForEach(Recipient.Network.allCases, id: \.self) { network in
                        card(network)
                            .zIndex(choice == network ? 1 : 0)
                    }
                }
                WalletCodeStrip(
                    code: OnboardingCode(choice.map(USSD.balance(for:)) ?? "*182#"),
                    caption: String(starhash: "Check Balance")
                )
                .opacity(choice == nil ? 0.4 : 1)
            }
            .frame(maxWidth: OnboardingMetrics.stageWidth)
            .padding(.horizontal, OnboardingMetrics.stagePadding)
        } actions: {
            Button("Continue", action: save)
                .buttonStyle(.starhashPrimaryGlowing)
                .disabled(choice == nil)
        }
        .animation(.spring(duration: 0.45, bounce: 0.3), value: choice)
        .onAppear {
            if choice == nil { choice = owner.chosenWallet }
        }
    }

    private func card(_ network: Recipient.Network) -> some View {
        let isChosen = choice == network
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        return Button {
            guard choice != network else { return }
            choice = network
            rings += 1
        } label: {
            // The logo says it all: no name or numbers under it.
            WalletLogo(wallet: network, height: 58)
                .saturation(isChosen ? 1 : 0)
                // Airtel's red goes near black without its colour, which a
                // dark card swallows.
                .brightness(!isChosen && colorScheme == .dark && network == .airtel ? 0.55 : 0)
                .opacity(isChosen ? 1 : 0.5)
                .scaleEffect(isChosen ? 1.08 : 0.94)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity)
            .frame(height: 190)
            .background {
                ZStack {
                    shape.fill(Color.starhashCard)
                    shape.fill(.starhashAccentLit).opacity(isChosen ? 1 : 0)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(PressScaleButtonStyle())
        .background {
            if isChosen, rings > 0, !reduceMotion {
                CarrierRing(shape: shape, color: network.ringColor).id(rings)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(network.walletName), \(network.prefixes)")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func save() {
        guard let choice else { return }
        owner.choose(choice)
        onDone()
    }
}

/// A code and what it is for: the wallet's own, on the carrier's screen.
private struct WalletCodeStrip: View {
    let code: OnboardingCode
    let caption: String

    var body: some View {
        VStack(spacing: 10) {
            OnboardingCodeText(code: code)
                .frame(maxWidth: .infinity, minHeight: 58)
                .padding(.horizontal, 12)
                .onboardingGlassCard()
            Text(verbatim: caption)
                .font(.starhashFixed(14, weight: .medium))
                .foregroundStyle(Color.starhashSecondaryText)
                .contentTransition(.opacity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption)
        .accessibilityValue(code.text)
    }
}

/// One ring in the carrier's colour, out from the card chosen and gone.
private struct CarrierRing: View {
    let shape: RoundedRectangle
    let color: Color

    @State private var isOut = false

    var body: some View {
        shape
            .stroke(color, lineWidth: isOut ? 1 : 6)
            .scaleEffect(isOut ? 1.3 : 1)
            .opacity(isOut ? 0 : 0.9)
            .onAppear {
                withAnimation(.easeOut(duration: 0.7)) { isOut = true }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension Recipient.Network {
    /// The ring round the card chosen on onboarding's carrier step: the
    /// carrier's own colour. Everywhere else it lives only in its logo.
    var ringColor: Color {
        switch self {
        case .mtn: .starhashMTN
        case .airtel: .starhashAirtel
        }
    }

    /// Which numbers are on it, for VoiceOver: the card shows its logo only.
    var prefixes: String {
        switch self {
        case .mtn: "Numbers starting 078 or 079"
        case .airtel: "Numbers starting 072 or 073"
        }
    }
}
