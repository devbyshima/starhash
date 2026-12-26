import StarHashKit
import SwiftUI

// What the story shows StarHash doing: Pay, a payment as a row in
// Transactions, and as part of the Report.

// MARK: - The payment

/// The payment the story makes, on Pay and then in Transactions and the
/// Report.
@MainActor @Observable
final class StoryPayment {
    enum Place { case keypad, recipients }

    static let recipients = [OnboardingSample.mama, OnboardingSample.eric, OnboardingSample.coffee]

    var place = Place.keypad
    var input = AmountInput(value: OnboardingSample.amount)
    /// Who was tapped, while the iPhone's prompt is up.
    var calling: Recipient? {
        didSet { if let calling { recipient = calling } }
    }
    private(set) var recipient = StoryPayment.recipients[0]
    /// Bumped by Pay with nothing typed, which shakes the amount.
    private(set) var shakes = 0

    private let id = UUID()
    /// When it was called.
    private var date = Date.now

    var amount: Int { input.value }

    /// The payment as Transactions keeps it.
    func transaction(isConfirmed: Bool) -> StarHashKit.Transaction {
        OnboardingSample.payment(id: id, to: recipient, amount: amount, date: date, isConfirmed: isConfirmed)
    }

    /// At the keypad, with the code's amount on it.
    func begin() {
        startOver()
        input = AmountInput(value: OnboardingSample.amount)
    }

    /// Back at the keypad, with what was typed.
    func startOver() {
        calling = nil
        place = .keypad
    }

    /// The wall's scanner: whether the code it found is up, to be paid, and
    /// who, while the prompt is.
    var isScanned = false
    var scanCalling: Recipient?

    func payScanned(reduceMotion: Bool) {
        withAnimation(.onboardingPrompt(reduceMotion: reduceMotion)) { scanCalling = OnboardingSample.mama }
    }

    /// Pay, pressed: on to who it is for.
    func pay(reduceMotion: Bool) {
        guard !input.isZero else { return shakes += 1 }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .storyPush) { place = .recipients }
    }

    func shake() { shakes += 1 }

    /// Leaving Pay, called or gone past, the payment is made, for something.
    func make() {
        if input.isZero { input = AmountInput(value: OnboardingSample.amount) }
        date = .now
    }
}

extension Animation {
    /// One of Pay's pages giving way to the next.
    static var storyPush: Animation { .spring(duration: 0.45, bounce: 0.12) }
}

// MARK: - Pay

/// Pay's two pages, as they are: the keypad, then the recipient list, where
/// a tap brings the iPhone's prompt. The keypad's Pay is the button at the
/// foot of the screen (`OnboardingStory`), in Continue's place: there is
/// only ever one to press.
struct StoryPayStage: View {
    let story: StoryPayment
    let scene: Namespace.ID
    /// The amount is still on its way here from the code.
    let awaitsAmount: Bool
    let onCall: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            switch story.place {
            case .keypad:
                keypad.transition(.onboardingPush(forward: false, reduceMotion: reduceMotion))
            case .recipients:
                recipients.transition(.onboardingPush(forward: true, reduceMotion: reduceMotion))
            }
        }
        // Its pages at the size they are drawn for: the stage has no room
        // for more.
        .dynamicTypeSize(.large)
    }

    // MARK: The keypad

    private var keypad: some View {
        VStack(spacing: 0) {
            PayAmountDisplay(amount: story.amount, size: 84, shakes: story.shakes) { text in
                guard let pasted = AmountInput(pasted: text) else { return story.shake() }
                withAnimation(.snappy(duration: 0.2)) { story.input = pasted }
            }
            .matchedGeometryEffect(id: StoryPart.amount, in: scene, properties: .position)
            .opacity(awaitsAmount ? 0 : 1)
            .frame(height: 96)
            .padding(.bottom, 6)
            PayKeypad(onKey: press, canClear: !story.input.isZero)
                .frame(maxHeight: 300)
                .padding(.vertical, 8)
                .onboardingGlassCard()
                .onboardingNudge(story.input.isZero)
        }
    }

    private func press(_ key: AmountInput.Key) -> Bool {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { story.input.apply(key) }
    }

    // MARK: The recipients

    private var recipients: some View {
        VStack(spacing: 12) {
            ZStack {
                Text("Select a recipient")
                    .font(PickerType.title)
                    .foregroundStyle(Color.starhashPrimaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 52)
                HStack {
                    SwapGlassButton(symbol: "chevron.left", label: "Back") {
                        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .storyPush) { story.startOver() }
                    }
                    Spacer()
                }
            }
            // The prompt covers the page's bar too.
            .opacity(story.calling == nil ? 1 : 0.3)
            .allowsHitTesting(story.calling == nil)
            OnboardingRecipients(
                section: "Recent",
                recipients: StoryPayment.recipients,
                amount: story.amount,
                calling: Bindable(story).calling,
                onCall: onCall
            )
            .onboardingNudge(true)
        }
    }
}

// MARK: - Kept

/// Today in Transactions, the payment on top: Pending until the wallet's
/// message comes, drops onto it and the badge goes, as auto-verify does it.
/// A tap on a row opens its page.
struct StoryKeptStage: View {
    let story: StoryPayment
    /// The message comes once it is looked at.
    let isPlaying: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var message = Message.away
    @State private var isConfirmed = false
    @State private var opened: UUID?

    private enum Message { case away, shown, landed }

    private var transactions: [StarHashKit.Transaction] {
        [story.transaction(isConfirmed: isConfirmed), OnboardingSample.received, OnboardingSample.coffees]
    }

    var body: some View {
        ZStack(alignment: .top) {
            if let transaction = transactions.first(where: { $0.id == opened }) {
                OnboardingTransactionPage(transaction: transaction) { open(nil) }
                    .transition(.onboardingPush(forward: true, reduceMotion: reduceMotion))
            } else {
                VStack(spacing: 10) {
                    banner
                    OnboardingTransactions(transactions: transactions) { open($0) }
                }
                .transition(.onboardingPush(forward: false, reduceMotion: reduceMotion))
            }
        }
        // Up under the title: the message's place is the space between.
        .frame(maxHeight: .infinity, alignment: .top)
        .dynamicTypeSize(.large)
        .task(id: isPlaying) { if isPlaying { await deliver() } }
    }

    private var banner: some View {
        StoryMessage(amount: story.amount, name: story.recipient.shownName, wallet: .mtn)
        .scaleEffect(message == .landed && !reduceMotion ? 0.72 : 1)
        .offset(y: reduceMotion ? 0 : message == .away ? -70 : message == .landed ? 104 : 0)
        .opacity(message == .shown ? 1 : 0)
        .blur(radius: message == .landed && !reduceMotion ? 5 : 0)
        .zIndex(1)
        .accessibilityHidden(true)
    }

    private func open(_ id: UUID?) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .storyPush) { opened = id }
    }

    /// The message comes, is read and lands on its payment.
    private func deliver() async {
        guard !isConfirmed else { return }
        let haptics = OnboardingHaptics.shared
        try? await Task.sleep(for: .seconds(1.2))
        guard !Task.isCancelled else { return }
        withAnimation(.spring(duration: 0.5, bounce: 0.25)) { message = .shown }
        haptics.land()
        try? await Task.sleep(for: .seconds(1.2))
        guard !Task.isCancelled else { return }
        withAnimation(.easeIn(duration: 0.24)) { message = .landed }
        try? await Task.sleep(for: .seconds(0.2))
        guard !Task.isCancelled else { return }
        withAnimation(.spring(duration: 0.4, bounce: 0.45)) { isConfirmed = true }
        haptics.success()
        AccessibilityNotification.Announcement(String(starhash: "Confirmed")).post()
    }
}

// MARK: - Spent

/// The Report's categories: the ring and its rows, the payment just made
/// landing in its own once they are drawn. A tap on either picks a category
/// out, and what it came to shows in the middle.
struct StorySpentStage: View {
    let story: StoryPayment
    /// It lands once it is looked at.
    let isPlaying: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var chosen: TransactionCategory?
    /// The payment just made, counted once the ring is drawn.
    @State private var hasLanded = false

    private var report: SpendingReport {
        SpendingReport(
            transactions: OnboardingSample.week + (hasLanded ? [story.transaction(isConfirmed: true)] : []),
            period: .week, anchor: .now, now: .now, calendar: .current
        )
    }

    var body: some View {
        let report = report
        VStack(spacing: 14) {
            ReportRing(categories: report.categories, total: report.totals.spent, chosen: $chosen)
                .frame(maxWidth: 190, maxHeight: 190)
            VStack(spacing: 0) {
                ForEach(report.categories) { item in
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { chosen = chosen == item.category ? nil : item.category }
                    } label: {
                        ReportCategoryRow(item: item, chosen: chosen)
                            .contentTransition(.numericText())
                    }
                    .buttonStyle(ReportRowStyle())
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .onboardingGlassCard()
        // The ring gives up its height first, on a small iPhone.
        .padding(.top, 8)
        .frame(maxHeight: .infinity)
        .dynamicTypeSize(.large)
        .task(id: isPlaying) {
            guard isPlaying, !hasLanded else { return }
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.3 : 1.1))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.6, bounce: 0.3)) { hasLanded = true }
            OnboardingHaptics.shared.land()
        }
    }
}

/// The wallet's message, as iOS shows one.
struct StoryMessage: View {
    let amount: Int
    let name: String
    let wallet: Recipient.Network
    /// What the message goes on to say, where there is room for it.
    var fee: Int?
    var balance: Int?

    /// In the carrier's words, which are English whatever StarHash's
    /// language.
    private var text: String {
        var text = "\(Money.format(amount)) RWF transferred to \(name)"
        if let fee { text += ". Fee was: \(Money.format(fee)) RWF" }
        if let balance { text += ". New balance: \(Money.format(balance)) RWF" }
        return text
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(symbol: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Color.starhashOnConfirmed)
                .frame(width: 38, height: 38)
                .background(Color.starhashConfirmed, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: wallet.messagesName)
                    .font(.starhashFixed(15, weight: .semibold))
                    .foregroundStyle(Color.starhashPrimaryText)
                Text(verbatim: text)
                    .font(.starhashFixed(13))
                    .foregroundStyle(Color.starhashSecondaryText)
                    .lineLimit(fee == nil ? 1 : 2)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .onboardingGlassCard()
    }
}
