import StarHashKit
import SwiftUI

// What onboarding's stages are made of: the app's own rows, buttons and
// pages with stand-in payments in them, so what is tried here is what is
// done later. Nothing here is dialled or saved.

// MARK: - The payments shown

/// Stand-in people, shops and payments, the same on every stage.
enum OnboardingSample {
    /// Who the payment is to: a name short enough for its badge beside it.
    static let mama = Recipient(name: "Mama", destination: "0788123456", kind: .phone)
    static let eric = Recipient(name: "Eric Keza", destination: "0732123456", kind: .phone)
    static let grace = Recipient(name: "Grace Uwase", destination: "0788654321", kind: .phone)
    static let ariane = Recipient(name: "Ariane Ishimwe", destination: "0791234567", kind: .phone)
    static let coffee = Recipient(name: String(starhash: "Coffee Shop"), destination: "123456", kind: .merchant)
    static let market = Recipient(name: String(starhash: "Market"), destination: "234567", kind: .merchant)
    static let pharmacy = Recipient(name: String(starhash: "Pharmacy"), destination: "345678", kind: .merchant)

    static let amount = 5_000
    /// What is left in the wallet before the payment made on the stage.
    private static let balance = 120_000

    /// Money received earlier today, and a coffee before it.
    static let received = Transaction(
        direction: .incoming, counterparty: grace, amount: 35_000, date: today(hoursAgo: 1), status: .confirmed,
        source: .sms, reference: "12039485711", balanceAfter: balance, wallet: .mtn
    )
    static let coffees = Transaction(
        direction: .outgoing, counterparty: coffee, amount: 4_500, fee: 0, date: today(hoursAgo: 3), status: .confirmed,
        source: .app, reference: "12039411902", balanceAfter: balance - 35_000, category: TransactionCategory.restaurant.rawValue, wallet: .mtn
    )

    /// The week so far, the two above in it, spread over its days.
    static let week: [StarHashKit.Transaction] = [received, coffees] + [
        (market, 12_000, TransactionCategory.groceries), (coffee, 14_000, .restaurant),
        (Recipient(name: "Moto", destination: "456789", kind: .merchant), 6_500, .transport), (eric, 2_000, nil),
    ].enumerated().map { index, payment in
        Transaction(
            direction: .outgoing, counterparty: payment.0, amount: payment.1, fee: 0, date: thisWeek(daysAgo: index + 1),
            status: .confirmed, source: .app, category: payment.2?.rawValue, wallet: .mtn
        )
    }

    /// The payment made on the stage, as StarHash keeps it: Pending as it
    /// is dialled, and with its fee and balance once its message comes.
    static func payment(id: UUID, to recipient: Recipient, amount: Int, date: Date = .now, isConfirmed: Bool, wallet: Recipient.Network = .mtn) -> StarHashKit.Transaction {
        let fee = Tariff.fee(sending: amount, to: recipient, from: wallet)
        let left = balance - amount - (fee ?? 0)
        return Transaction(
            id: id, direction: .outgoing, counterparty: recipient, amount: amount, fee: isConfirmed ? fee : nil, date: date,
            status: isConfirmed ? .confirmed : .pending, source: .app, reference: isConfirmed ? "12039502846" : nil,
            balanceAfter: isConfirmed && left >= 0 ? left : nil, wallet: wallet
        )
    }

    private static func today(hoursAgo hours: Double) -> Date {
        max(Calendar.current.startOfDay(for: .now), .now.addingTimeInterval(-hours * 3_600))
    }

    /// No earlier than the week's Monday.
    private static func thisWeek(daysAgo days: Int) -> Date {
        let start = ActivityPeriod.week.interval(now: .now, calendar: .current)?.start ?? .distantPast
        return max(start, .now.addingTimeInterval(-Double(days) * 86_400))
    }
}

// MARK: - The code

/// A code in the pieces it is drawn in, the ones the owner chose marked.
struct OnboardingCode: Equatable {
    let pieces: [String]
    var marked: Set<Int> = []

    /// A code as it is, with nothing chosen in it.
    init(_ code: String) {
        pieces = [code]
    }

    /// The code StarHash would dial, cut round the number and the amount.
    init(paying recipient: Recipient, amount: Int, from wallet: Recipient.Network = .mtn) {
        let whole = USSD.payment(to: recipient, amount: amount, from: wallet)
        guard let range = whole.range(of: recipient.destination) else {
            pieces = [whole]
            return
        }
        pieces = [String(whole[..<range.lowerBound]), recipient.destination, "*", String(amount), "#"]
        marked = [1, 3]
    }

    var text: String { pieces.joined() }
}

/// A code with the number and the amount marked where they went in.
struct OnboardingCodeText: View {
    let code: OnboardingCode

    var body: some View {
        // All of it a size down where it does not fit, never a piece of it.
        ViewThatFits(in: .horizontal) {
            line(18)
            line(16)
            line(14)
            line(12)
        }
        .foregroundStyle(Color.starhashPrimaryText)
        .lineLimit(1)
    }

    private func line(_ size: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(code.pieces.indices, id: \.self) { index in
                let isMarked = code.marked.contains(index)
                Text(verbatim: code.pieces[index])
                    .contentTransition(.numericText())
                    .padding(.vertical, 3)
                    .padding(.horizontal, isMarked ? 4 : 0)
                    .background {
                        if isMarked {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.pickerMatchBackground)
                        }
                    }
            }
        }
        .font(.starhashFixed(size, weight: .semibold).monospacedDigit())
        .fixedSize()
    }
}

/// What the iPhone asks before it dials: the whole code, Cancel and Call.
struct OnboardingCallPrompt: View {
    let code: OnboardingCode
    let onCancel: () -> Void
    let onCall: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            OnboardingCodeText(code: code)
                .frame(maxWidth: .infinity, minHeight: 32)
            HStack(spacing: 8) {
                button("Cancel", action: onCancel)
                button("Call", action: onCall)
            }
        }
        .padding(.top, 22)
        .padding([.horizontal, .bottom], 14)
        .onboardingGlassCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(code.text)
        .accessibilityAddTraits(.isModal)
    }

    private func button(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.starhashFixed(17, weight: .semibold))
                .foregroundStyle(Color.starhashPrimaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Color.starhashPrimaryText.opacity(0.1), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.onboardingCard)
    }
}

// MARK: - The recipient list

/// A section of the recipient list with the total under it, as Pay shows
/// them. A tap on a row pays: the iPhone's prompt comes up over the list
/// with the code.
struct OnboardingRecipients: View {
    let section: String
    let recipients: [Recipient]
    let amount: Int
    /// Who was tapped, while the prompt is up.
    @Binding var calling: Recipient?
    /// The ones still known by their number alone.
    var unnamed: Set<Recipient> = []
    /// Whose photo is in the owner's contacts; a stand-in has none.
    var photoContactID: (Recipient) -> String? = { _ in nil }
    /// Call, tapped. The prompt goes either way.
    var onCall: () -> Void = {}

    var body: some View {
        VStack(spacing: 10) {
            OnboardingRecipientSection(section: section, recipients: recipients, calling: $calling, unnamed: unnamed, photoContactID: photoContactID)
            PickerTotalBar(amount: amount)
        }
        .onboardingPrompt(calling: $calling, amount: amount, onCall: onCall)
    }
}

/// The section alone, on glass: its label and its rows.
struct OnboardingRecipientSection: View {
    /// "Recent", "Contacts" or "Nearby".
    let section: String
    let recipients: [Recipient]
    @Binding var calling: Recipient?
    var unnamed: Set<Recipient> = []
    var photoContactID: (Recipient) -> String? = { _ in nil }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            PickerBand(title: section)
            // By place, so a row can go from one person to another.
            ForEach(Array(recipients.enumerated()), id: \.offset) { index, recipient in
                row(recipient, isLast: index == recipients.count - 1)
                    .transition(.opacity)
            }
        }
        .padding(.bottom, 6)
        .clipShape(RoundedRectangle(cornerRadius: OnboardingMetrics.cardRadius, style: .continuous))
        .onboardingGlassCard()
    }

    private func row(_ recipient: Recipient, isLast: Bool) -> some View {
        let isNamed = !unnamed.contains(recipient)
        return Button {
            OnboardingHaptics.shared.land()
            withAnimation(.onboardingPrompt(reduceMotion: reduceMotion)) { calling = recipient }
        } label: {
            RecipientRowLabel(
                title: Text(verbatim: isNamed ? recipient.shownName : recipient.formattedDestination),
                subtitle: isNamed ? recipient.formattedDestination : kind(of: recipient),
                showsDivider: !isLast
            ) {
                OnboardingRecipientTile(recipient: recipient, isNamed: isNamed, photoContactID: photoContactID(recipient))
            }
            .contentTransition(.numericText())
        }
        // As the list's: silent as it goes down, felt as it pays.
        .buttonStyle(HighlightRowButtonStyle(pressHaptic: false))
        .accessibilityElement(children: .combine)
    }

    /// "MTN number", as the list says of one with no name.
    private func kind(of recipient: Recipient) -> String {
        guard let network = recipient.network else { return String(starhash: "Merchant code") }
        return String(starhash: "\(network.name) number")
    }
}

/// A silhouette for a bare number, the initials or the photo of someone
/// with a name, a shop's storefront. It turns over from one to the next.
private struct OnboardingRecipientTile: View {
    let recipient: Recipient
    let isNamed: Bool
    let photoContactID: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // In a stack of its own, or a photo keeps its own fade instead.
            ZStack {
                RecipientTile(tile: isNamed ? .for(recipient, photoContactID: photoContactID) : .shadow(seed: recipient.destination), size: 44)
            }
            .id(isNamed ? recipient.destination : "")
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .turningOver(from: -180), removal: .turningOver(from: 180)))
        }
    }
}

private extension AnyTransition {
    static func turningOver(from degrees: Double) -> AnyTransition {
        .modifier(active: TurningOver(degrees: degrees), identity: TurningOver(degrees: 0))
    }
}

/// One side of something turning over: only there while it faces the front.
private struct TurningOver: ViewModifier, Animatable {
    nonisolated var animatableData: Double

    nonisolated init(degrees: Double) {
        animatableData = degrees
    }

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(animatableData), axis: (x: 0, y: 1, z: 0), perspective: 0.3)
            .opacity(abs(animatableData) < 90 ? 1 : 0)
    }
}

extension Animation {
    static func onboardingPrompt(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0.2)
    }
}

extension View {
    /// The iPhone's prompt over a stage, which steps back while it is up.
    func onboardingPrompt(calling: Binding<Recipient?>, amount: Int, onCall: @escaping () -> Void = {}) -> some View {
        modifier(OnboardingPromptOver(calling: calling, amount: amount, onCall: onCall))
    }
}

private struct OnboardingPromptOver: ViewModifier {
    @Binding var calling: Recipient?
    let amount: Int
    let onCall: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.onboardingWallet) private var wallet

    func body(content: Content) -> some View {
        content
            .opacity(calling == nil ? 1 : 0.3)
            .blur(radius: calling == nil ? 0 : 2)
            .allowsHitTesting(calling == nil)
            .accessibilityHidden(calling != nil)
            .overlay {
                if let calling {
                    OnboardingCallPrompt(code: OnboardingCode(paying: calling, amount: amount, from: wallet)) {
                        close()
                    } onCall: {
                        close()
                        onCall()
                    }
                    .padding(.horizontal, 14)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.88).combined(with: .opacity))
                }
            }
    }

    private func close() {
        withAnimation(.onboardingPrompt(reduceMotion: reduceMotion)) { calling = nil }
    }
}

// MARK: - Transactions

/// Today's payments on glass, as Transactions lists them: a tap on one
/// opens it.
struct OnboardingTransactions: View {
    let transactions: [StarHashKit.Transaction]
    let open: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(ActivitySummary.dayTitle(for: .now, now: .now, calendar: .current, locale: .starhash))
                .starhashFont(15, weight: .semibold, relativeTo: .subheadline)
                .foregroundStyle(Color.starhashSecondaryText)
                .padding(.horizontal, 11)
                .padding(.top, 16)
                .padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)
            ForEach(transactions) { transaction in
                Button {
                    TapHaptic.play()
                    open(transaction.id)
                } label: {
                    ActivityTransactionRow(transaction: transaction, showsDate: false, showsDivider: transaction.id != transactions.last?.id)
                        .padding(.horizontal, 11)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ActivityRowButtonStyle())
            }
        }
        .padding(.bottom, 8)
        .clipShape(RoundedRectangle(cornerRadius: OnboardingMetrics.cardRadius, style: .continuous))
        .onboardingGlassCard()
    }
}

// MARK: - A page opened

/// A page opened from a stage, in the stage's place: the back button the
/// app puts there, and the page under it, which scrolls.
struct OnboardingOpenedPage<Content: View>: View {
    let onBack: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, 2)
                .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        // It fades out at its foot, over the control and Continue.
        .mask {
            VStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 24)
            }
        }
        .overlay(alignment: .topLeading) {
            SwapGlassButton(symbol: "chevron.left", label: "Back", action: onBack)
        }
    }
}

/// A transaction's own page: who, when and how much, then its details.
struct OnboardingTransactionPage: View {
    let transaction: StarHashKit.Transaction
    let onBack: () -> Void

    var body: some View {
        OnboardingOpenedPage(onBack: onBack) {
            VStack(spacing: 24) {
                TransactionHero(transaction: transaction)
                TransactionDetailCards(transaction: transaction) {
                    DetailRow("Category", transaction.activityCategoryTitle)
                }
            }
        }
    }
}

extension AnyTransition {
    /// A page pushed over a stage, and the stage it covers.
    @MainActor static func onboardingPush(forward: Bool, reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .offset(x: forward ? 60 : -60).combined(with: .opacity).combined(with: AnyTransition(.blurReplace))
    }
}

// MARK: - A nudge

extension EnvironmentValues {
    /// The wallet a stage's codes are dialled from.
    @Entry var onboardingWallet = Recipient.Network.mtn
}

extension View {
    /// Two small breaths on what is to be touched next, once it has been
    /// left waiting and now and then after. Never with Reduce Motion.
    func onboardingNudge(_ isOn: Bool) -> some View {
        modifier(OnboardingNudge(isOn: isOn))
    }
}

private struct OnboardingNudge: ViewModifier {
    let isOn: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var beats = 0

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: 1.0, trigger: beats) { view, scale in
                view.scaleEffect(scale)
            } keyframes: { _ in
                CubicKeyframe(1.022, duration: 0.18)
                CubicKeyframe(1, duration: 0.24)
                CubicKeyframe(1.022, duration: 0.18)
                CubicKeyframe(1, duration: 0.34)
            }
            .task(id: isOn) {
                guard isOn, !reduceMotion else { return }
                var wait = 2.5
                while (try? await Task.sleep(for: .seconds(wait))) != nil {
                    beats += 1
                    wait = 6
                }
            }
    }
}
