import StarHashKit
import SwiftUI

/// Contacts, before its prompt: the recipient list's numbers turning into
/// the people they belong to, one after another with a tick, as they do
/// once StarHash can read them. Stand-ins, until the owner says yes. Then
/// they turn over again into the owner's own contacts, with the photos they
/// have (`ContactPreview`), and wait for Continue. It is the list as it
/// will be: a tap on someone brings up their code, though nothing here is
/// dialled.
///
/// Access given before (a replay) has the owner's own from the start, and
/// someone with no one to pay in their contacts keeps the stand-ins.
struct OnboardingContactsPage: View {
    let onDone: () -> Void

    @Environment(Owner.self) private var owner
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var people = Self.standIns
    /// The rows still showing their number.
    @State private var unnamed = Set(Self.standIns)
    /// The owner's own contacts, once they are to be shown.
    @State private var theirs: [Recipient] = []
    @State private var calling: Recipient?
    /// Which time the rows are turning over; a later one takes over from
    /// one still going.
    @State private var turn = 0

    private static let standIns = [OnboardingSample.mama, OnboardingSample.ariane, OnboardingSample.eric, OnboardingSample.grace]

    var body: some View {
        OnboardingPermissionPage(
            title: "Pay your contacts",
            line: "They stay on your iPhone.",
            ask: { await SettingsContactsAccess.request() },
            onAllowed: showTheirs,
            onDone: onDone
        ) {
            OnboardingRecipients(
                section: "Contacts", recipients: people, amount: OnboardingSample.amount, calling: $calling, unnamed: unnamed,
                // Never a photo on a stand-in who has a contact's name.
                photoContactID: { theirs.contains($0) ? PayContacts.shared.photoContactID(for: $0) : nil }
            )
            .dynamicTypeSize(.large)
            .frame(maxWidth: OnboardingMetrics.stageWidth)
            .padding(.horizontal, OnboardingMetrics.stagePadding)
        }
        .task { await nameThem() }
    }

    /// The numbers turn into names as the page is read.
    private func nameThem() async {
        guard !unnamed.isEmpty else { return }
        OnboardingHaptics.shared.prepare()
        async let start: ()? = reduceMotion ? nil : try? await Task.sleep(for: .seconds(1.1))
        let own = SettingsContactsAccess.isAllowed ? await ownContacts() : []
        _ = await start
        // Continue was quicker, and has turned them over already.
        guard !Task.isCancelled, theirs.isEmpty else { return }
        theirs = own
        await turnOver(to: own.isEmpty ? Self.standIns : own)
    }

    /// After a yes. False when there is no one new to show.
    private func showTheirs() async -> Bool {
        guard theirs.isEmpty else { return false }
        let own = await ownContacts()
        guard !own.isEmpty, theirs.isEmpty else { return false }
        theirs = own
        withAnimation(.onboardingPrompt(reduceMotion: reduceMotion)) { calling = nil }
        await turnOver(to: own)
        return true
    }

    /// Each row turns over to who it is now, one after another.
    private func turnOver(to next: [Recipient]) async {
        turn += 1
        let current = turn
        guard !reduceMotion else {
            (people, unnamed) = (next, [])
            return
        }
        // Fewer than there were: the rest go first.
        if people.count > next.count {
            withAnimation(.smooth(duration: 0.35)) { people = Array(people.prefix(next.count)) }
        }
        for (index, person) in next.enumerated() {
            guard !Task.isCancelled, turn == current else { return }
            withAnimation(.spring(duration: 0.5, bounce: 0.3)) {
                unnamed.remove(people[index])
                people[index] = person
            }
            OnboardingHaptics.shared.tick()
            try? await Task.sleep(for: .seconds(0.26 - 0.04 * Double(index)))
        }
    }

    /// Up to four of the owner's own contacts, their photos read, so a row
    /// has its photo as it turns over.
    private func ownContacts() async -> [Recipient] {
        await PayContacts.shared.loadIfAllowed()
        let own = ContactPreview.people(
            in: PayContacts.shared.contacts, limit: Self.standIns.count,
            leavingOut: [owner.defaultSIM, owner.otherSIM].compactMap(\.self), hasPhoto: \.hasPhoto
        )
        for id in own.compactMap(PayContacts.shared.photoContactID) {
            await ContactPhotos.shared.load(id)
        }
        return own
    }
}
