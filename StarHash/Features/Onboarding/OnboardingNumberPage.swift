import StarHashKit
import SwiftUI

/// Onboarding's number step, after the wallet: the owner's name and wallet
/// number, for the QR code others scan to pay them (Settings' Profile keeps
/// them after). Dialling never needs the number, since the call goes out
/// from the SIM in the phone, so it can wait: Continue moves on with or
/// without it.
///
/// The code itself is on the stage and is made as they type, more of it
/// with every letter and digit (`OwnerCodeView`). Whole, a tap stands it up
/// as their own little tree, turning, and another lays it flat again.
struct OnboardingNumberPage: View {
    let onDone: () -> Void

    @State private var typing = CodeTyping()

    var body: some View {
        OnboardingPage(
            title: "Get paid with a scan",
            line: "Your name and number go in your QR code.",
            keepsStage: true
        ) {
            OwnerCodeView(typing: typing)
                .frame(maxWidth: 300, maxHeight: 300)
                .padding(.vertical, 8)
        } actions: {
            ProfileFields(onGlass: true, typing: $typing)
                .onboardingPassing()
            Button("Continue", action: onDone)
                .buttonStyle(.starhashPrimaryGlowing)
                .padding(.top, 8)
        }
        .contentShape(Rectangle())
        .onTapGesture { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
    }
}
