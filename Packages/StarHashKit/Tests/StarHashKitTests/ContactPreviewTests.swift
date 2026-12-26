import Testing
@testable import StarHashKit

/// Whom onboarding shows of the owner's own contacts.
@Suite("Contacts in onboarding")
struct ContactPreviewTests {
    struct Contact: RecipientContact {
        let name: String
        let recipients: [Recipient]
        let hasPhoto: Bool

        init(_ name: String?, _ numbers: String..., photo: Bool = false) {
            self.name = name ?? ""
            recipients = numbers.map { Recipient(input: $0, name: name)! }
            hasPhoto = photo
        }
    }

    private func names(_ contacts: [Contact], limit: Int = 4, own: [Recipient] = []) -> [String?] {
        ContactPreview.people(in: contacts, limit: limit, leavingOut: own, hasPhoto: \.hasPhoto).map(\.name)
    }

    /// Each in the contacts' own order.
    @Test func photosComeFirstThenPhonesThenMerchantCodes() {
        let contacts = [
            Contact("Moto", "020205"), Contact("Aline", "0788111111"), Contact("Bosco", "0788222222", photo: true),
            Contact("Claire", "0732333333"), Contact("Diane", "0788444444", photo: true),
        ]
        #expect(names(contacts, limit: 5) == ["Bosco", "Diane", "Aline", "Claire", "Moto"])
        #expect(names(contacts) == ["Bosco", "Diane", "Aline", "Claire"])
    }

    @Test func someoneSavedTwiceOrWithTwoNumbersIsThereOnceAtTheirPhone() {
        let contacts = [
            Contact("Aline", "020205", "0788111111"), Contact("Aline Work", "0788111111"), Contact("Bosco", "0788222222", "0732222222"),
        ]
        let people = ContactPreview.people(in: contacts, limit: 4, hasPhoto: \.hasPhoto)
        #expect(people.map(\.destination) == ["0788111111", "0788222222"])
    }

    /// Whichever of the card's numbers is the owner's.
    @Test func theOwnersOwnCardIsLeftOut() throws {
        let own = try #require(Recipient.ownNumber("+250 788 999 999"))
        #expect(names([Contact("Me", "0732999999", "0788999999", photo: true), Contact("Aline", "0788111111")], own: [own]) == ["Aline"])
    }

    @Test func aNumberWithNoNameIsNoOneToShow() {
        #expect(names([Contact(nil, "0788111111", photo: true)]).isEmpty)
        #expect(names([]).isEmpty)
    }
}
