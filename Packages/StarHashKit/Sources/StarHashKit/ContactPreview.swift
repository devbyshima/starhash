/// The few of the owner's own contacts onboarding shows once it may read
/// them.
public enum ContactPreview {
    /// Up to `limit` people from `contacts`, each once: those with a photo
    /// first, then those with a phone number, then merchant codes, and in
    /// the order of the contacts within each. A contact with no name is only
    /// a number, and the owner is not someone they pay, so neither is in it.
    public static func people<Contact: RecipientContact>(
        in contacts: [Contact],
        limit: Int,
        leavingOut own: [Recipient] = [],
        hasPhoto: (Contact) -> Bool
    ) -> [Recipient] {
        var seen = Set(own.map(\.identity))
        var ranked: [[Recipient]] = [[], [], []]
        for contact in contacts {
            let named = contact.recipients.filter { $0.name?.isEmpty == false }
            // A person's phone before a code saved with it.
            guard let recipient = named.first(where: { $0.kind == .phone }) ?? named.first,
                  // Every number of theirs, so no one is there twice and the
                  // owner's own card is not there for its other number.
                  seen.isDisjoint(with: contact.recipients.map(\.identity)) else { continue }
            seen.formUnion(contact.recipients.map(\.identity))
            ranked[hasPhoto(contact) ? 0 : recipient.kind == .phone ? 1 : 2].append(recipient)
        }
        return Array(ranked.joined().prefix(limit))
    }
}
