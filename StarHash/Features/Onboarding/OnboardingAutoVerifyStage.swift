import StarHashKit
import SwiftUI

/// What auto-verify does: a payment as it is just after Call, Pending and
/// waiting for its message; the wallet's message drops in and lands on it,
/// and it is confirmed with nothing touched, its fee and balance filling in
/// from the message. A tap on it opens the payment's page. The rows are
/// that page's (`TransactionDetailCards`), under its row in Transactions.
struct OnboardingAutoVerifyStage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.onboardingWallet) private var wallet
    @State private var message = MessagePlace.away
    @State private var filled = Filled.nothing
    @State private var isOpen = false
    @State private var id = UUID()
    @State private var date = Date.now

    private enum MessagePlace { case away, shown, landed }

    /// How much of the message is in the payment, one after another.
    private enum Filled: Int, Comparable {
        case nothing, status, fee, balance

        static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    var body: some View {
        ZStack {
            if isOpen {
                OnboardingTransactionPage(transaction: transaction(filled)) { open(false) }
                    // Its back button clear of the line above.
                    .padding(.top, 16)
                    .transition(.onboardingPush(forward: true, reduceMotion: reduceMotion))
            } else {
                payment
                    .transition(.onboardingPush(forward: false, reduceMotion: reduceMotion))
            }
        }
        .frame(maxHeight: .infinity)
        .dynamicTypeSize(.large)
        .frame(maxWidth: OnboardingMetrics.stageWidth)
        .padding(.horizontal, OnboardingMetrics.stagePadding)
        .task { try? await play() }
    }

    private func transaction(_ filled: Filled) -> StarHashKit.Transaction {
        OnboardingSample.payment(
            id: id, to: OnboardingSample.mama, amount: OnboardingSample.amount, date: date,
            isConfirmed: filled > .nothing, wallet: wallet
        )
    }

    // MARK: The payment

    /// Laid out whole and unseen first, so it grows down and the rows it
    /// opened with stay put.
    private var payment: some View {
        ZStack(alignment: .top) {
            card(.balance).hidden()
            Button {
                TapHaptic.play()
                open(true)
            } label: {
                card(filled)
                    .onboardingGlassCard(interactive: true)
            }
            .buttonStyle(.onboardingCard)
            .accessibilityElement(children: .combine)
        }
        // It comes in the room between the words and the payment.
        .overlay(alignment: .top) { banner.alignmentGuide(.top) { $0[.bottom] + 10 } }
    }

    private func card(_ filled: Filled) -> some View {
        let transaction = transaction(filled)
        return VStack(spacing: 0) {
            ActivityTransactionRow(transaction: transaction, showsDate: false)
                .padding(.bottom, 4)
            DetailRow(label: "Status") {
                TransactionStatusText(status: transaction.status)
                    .id(transaction.status)
                    .transition(change)
            }
            DetailRow(label: "Transaction ID") {
                DetailRow.words(transaction.reference ?? "Waiting for SMS")
                    .id(transaction.reference)
                    .transition(change)
            }
            if filled >= .fee, let fee = transaction.fee {
                DetailRow("Fee", fee == 0 ? "Free" : Money.formatWithCurrency(fee))
                    .transition(added)
            }
            if filled >= .balance, let balance = transaction.balanceAfter {
                DetailRow("Balance after", Money.formatWithCurrency(balance))
                    // Its Kinyarwanda is longer than the row.
                    .minimumScaleFactor(0.75)
                    .transition(added)
            }
        }
        // At its own height, so no line shrinks to fit as it grows.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .clipShape(RoundedRectangle(cornerRadius: OnboardingMetrics.cardRadius, style: .continuous))
    }

    /// Pending giving way to Confirmed.
    private var change: AnyTransition { reduceMotion ? .opacity : AnyTransition(.blurReplace) }

    /// A row the message brought.
    private var added: AnyTransition {
        reduceMotion ? .opacity : .offset(y: -14).combined(with: .opacity).combined(with: AnyTransition(.blurReplace))
    }

    private func open(_ isOpen: Bool) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .storyPush) { self.isOpen = isOpen }
    }

    // MARK: The message

    private var banner: some View {
        let confirmed = transaction(.balance)
        return StoryMessage(
            amount: confirmed.amount, name: confirmed.counterparty.shownName, wallet: wallet,
            fee: confirmed.fee, balance: confirmed.balanceAfter
        )
        .scaleEffect(message == .landed ? 0.72 : 1)
        .offset(y: message == .away ? -40 : message == .landed ? 120 : 0)
        .opacity(message == .shown ? 1 : 0)
        .blur(radius: message == .landed ? 5 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The message comes, is read, lands, and what it said fills in. With
    /// Reduce Motion it is all there.
    private func play() async throws {
        guard filled == .nothing else { return }
        guard !reduceMotion else {
            filled = .balance
            return
        }
        let haptics = OnboardingHaptics.shared
        haptics.prepare()
        try await onboardingPause(1.4)
        withAnimation(.spring(duration: 0.5, bounce: 0.25)) { message = .shown }
        haptics.land()
        try await onboardingPause(1.9)
        withAnimation(.easeIn(duration: 0.26)) { message = .landed }
        try await onboardingPause(0.2)
        withAnimation(.spring(duration: 0.45, bounce: 0.3)) { filled = .status }
        haptics.success()
        AccessibilityNotification.Announcement(String(starhash: "Confirmed")).post()
        for next in [Filled.fee, .balance] {
            try await onboardingPause(0.16)
            withAnimation(.spring(duration: 0.45, bounce: 0.2)) { filled = next }
            haptics.tick()
        }
    }
}
