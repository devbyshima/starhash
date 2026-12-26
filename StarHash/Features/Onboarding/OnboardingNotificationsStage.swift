import StarHashKit
import SwiftUI

/// What notifications are for: StarHash's own, in the words it will send
/// (`NotificationPlan` writes them), dropping onto the page one after
/// another, the newest on top, each felt as it lands. A tap on one opens
/// what it is about, as it will: the payment's page, or Transactions' week.
struct OnboardingNotificationsStage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How many have come, the newest first.
    @State private var shown = 0
    @State private var opened: String?

    private let notices: [NotificationPlan.Item]
    private let pending = OnboardingSample.payment(
        id: UUID(), to: OnboardingSample.mama, amount: OnboardingSample.amount, isConfirmed: false
    )

    init() {
        let settings = NotificationPlan.Settings()
        let week = NotificationPlan.scheduled(for: OnboardingSample.week, settings: settings, now: .now, calendar: .current)
        // In the order they come.
        notices = [
            week.first { $0.kind == .weeklySummary },
            NotificationPlan.after(.added(OnboardingSample.received), settings: settings),
            NotificationPlan.reminder(for: pending, settings: settings),
        ].compactMap(\.self)
    }

    var body: some View {
        ZStack(alignment: .top) {
            if let opened {
                page(opened)
                    // Its back button clear of the line above.
                    .padding(.top, 16)
                    .transition(.onboardingPush(forward: true, reduceMotion: reduceMotion))
            } else {
                list
                    .transition(.onboardingPush(forward: false, reduceMotion: reduceMotion))
            }
        }
        .dynamicTypeSize(.large)
        .frame(maxWidth: OnboardingMetrics.stageWidth)
        .padding(.horizontal, OnboardingMetrics.stagePadding)
        .task {
            guard shown == 0 else { return }
            guard !reduceMotion else {
                shown = notices.count
                return
            }
            OnboardingHaptics.shared.prepare()
            try? await Task.sleep(for: .seconds(0.9))
            while shown < notices.count {
                guard !Task.isCancelled else { return }
                withAnimation(.spring(duration: 0.5, bounce: 0.25)) { shown += 1 }
                OnboardingHaptics.shared.land()
                try? await Task.sleep(for: .seconds(0.75))
            }
        }
    }

    // MARK: What came

    /// All three laid out unseen, so the first lands where it will stay.
    private var list: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 8) {
                ForEach(notices, id: \.id) { label($0) }
            }
            .hidden()
            // Apart at rest, and one piece of glass while one drops in over
            // the one before.
            StarHashGlassContainer(spacing: 6) {
                VStack(spacing: 8) {
                    ForEach(notices.prefix(shown).reversed(), id: \.id) { notice in
                        Button { open(notice.id) } label: { label(notice).onboardingGlassCard(interactive: true) }
                            .buttonStyle(.onboardingCard)
                            .accessibilityElement(children: .combine)
                            .transition(reduceMotion ? .opacity : .offset(y: -70).combined(with: .opacity))
                    }
                }
                // As wide while empty, or the first would come in sideways.
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func label(_ notice: NotificationPlan.Item) -> some View {
        HStack(spacing: 12) {
            StarHashMarkShape()
                .fill(Color.starhashOnInk)
                .frame(width: 21, height: 21)
                .frame(width: 40, height: 40)
                .background(.starhashAccentLit, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: notice.title)
                    .font(.starhashFixed(15, weight: .semibold))
                    .foregroundStyle(Color.starhashPrimaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(verbatim: notice.body)
                    .font(.starhashFixed(14))
                    .foregroundStyle(Color.starhashSecondaryText)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .contentShape(Rectangle())
    }

    // MARK: What it opens

    private func open(_ id: String?) {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .storyPush) { opened = id }
    }

    @ViewBuilder
    private func page(_ id: String) -> some View {
        let transaction = [pending, OnboardingSample.received].first { $0.id == notices.first { $0.id == id }?.transactionID }
        if let transaction {
            OnboardingTransactionPage(transaction: transaction) { open(nil) }
        } else {
            OnboardingOpenedPage(onBack: { open(nil) }) {
                ActivitySummaryCard(
                    period: .week,
                    totals: ActivitySummary.totals(of: OnboardingSample.week),
                    buckets: ActivitySummary.buckets(
                        for: OnboardingSample.week, period: .week, now: .now, calendar: .current, locale: .starhash
                    ),
                    calendar: .current
                )
                .padding(.top, 58)
            }
        }
    }
}
