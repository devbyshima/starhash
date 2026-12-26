import Foundation
import Testing
@testable import StarHashKit

@Suite struct PaymentQRTests {
    // MARK: StarHash's own codes

    @Test func ownLinkRoundTrips() throws {
        let recipient = Recipient(name: "Ariane Ishimwe", destination: "0788123998", kind: .phone)
        let link = PaymentQR.link(for: recipient)
        #expect(link.absoluteString == "starhash://pay?to=0788123998&name=Ariane%20Ishimwe")
        let request = try #require(PaymentQR.parse(link.absoluteString))
        #expect(request.recipient == recipient)
        #expect(request.amount == nil)
    }

    @Test func ownLinkWithAmountAndMerchant() throws {
        let link = PaymentQR.link(for: Recipient(name: "Pili-Pili", destination: "020205", kind: .merchant), amount: 15_000)
        let request = try #require(PaymentQR.parse(link.absoluteString))
        #expect(request.recipient.kind == .merchant)
        #expect(request.recipient.destination == "020205")
        #expect(request.recipient.name == "Pili-Pili")
        #expect(request.amount == 15_000)
    }

    @Test func linkWithoutAName() throws {
        let request = try #require(PaymentQR.parse("starhash://pay?to=%2B250%20788%20123%20456"))
        #expect(request.recipient.destination == "0788123456")
        #expect(request.recipient.name == nil)
    }

    // MARK: USSD

    @Test func merchantUSSD() throws {
        let request = try #require(PaymentQR.parse("*182*8*1*020205#"))
        #expect(request.recipient == Recipient(destination: "020205", kind: .merchant))
        #expect(request.amount == nil)
    }

    @Test func merchantUSSDWithAmountAsTelLink() throws {
        let request = try #require(PaymentQR.parse("tel:*182*8*1*184522*2500%23"))
        #expect(request.recipient.destination == "184522")
        #expect(request.amount == 2_500)
    }

    @Test func transferUSSD() throws {
        let request = try #require(PaymentQR.parse("*182*1*1*0788123456#"))
        #expect(request.recipient.kind == .phone)
        #expect(request.recipient.destination == "0788123456")
    }

    // MARK: EMV

    /// Builds an EMV field: tag, two-digit length, value.
    private func field(_ tag: String, _ value: String) -> String {
        tag + String(format: "%02d", value.count) + value
    }

    @Test func emvMerchantPayload() throws {
        let account = field("00", "rw.momo.mtn") + field("01", "020205")
        let payload = field("00", "01") + field("01", "11") + field("26", account)
            + field("52", "5812") + field("53", "646") + field("54", "1500.00")
            + field("58", "RW") + field("59", "PILI-PILI INVEST") + field("60", "KIGALI") + "6304ABCD"
        let request = try #require(PaymentQR.parse(payload))
        #expect(request.recipient.kind == .merchant)
        #expect(request.recipient.destination == "020205")
        #expect(request.recipient.name == "Pili-Pili Invest")
        #expect(request.amount == 1_500)
        #expect(!request.isStarHashCode)
    }

    @Test func emvWithMobileNumberInAdditionalData() throws {
        let payload = field("00", "01") + field("26", field("00", "rw.wallet")) + field("59", "Jean")
            + field("62", field("02", "250788123456")) + "6304ABCD"
        let request = try #require(PaymentQR.parse(payload))
        #expect(request.recipient.destination == "0788123456")
        #expect(request.recipient.name == "Jean")
    }

    // MARK: Loose codes

    @Test func bareCodesAndNumbers() throws {
        #expect(PaymentQR.parse("020205")?.recipient == Recipient(destination: "020205", kind: .merchant))
        #expect(PaymentQR.parse("+250 788 123 456")?.recipient.destination == "0788123456")
        #expect(PaymentQR.parse("MoMo Pay: 184522")?.recipient.destination == "184522")
    }

    @Test func notPayable() {
        #expect(PaymentQR.parse("https://example.com/menu") == nil)
        #expect(PaymentQR.parse("WIFI:S:Cafe;T:WPA;P:secret;;") == nil)
        #expect(PaymentQR.parse("12") == nil)
        #expect(PaymentQR.parse("") == nil)
        // A link from elsewhere naming a number that is not Rwandan.
        #expect(PaymentQR.parse("https://pay.example.com/?phone=4155550123") == nil)
    }

    @Test func amountOutOfRangeIsDropped() throws {
        let request = try #require(PaymentQR.parse("starhash://pay?to=020205&amount=999999999"))
        #expect(request.amount == nil)
    }

    // MARK: Own number

    @Test func ownNumber() throws {
        #expect(Recipient.ownNumber("0788 123 456")?.destination == "0788123456")
        #expect(Recipient.ownNumber("+250 732 561 240")?.network == .airtel)
        #expect(Recipient.ownNumber("0712345678") == nil)
        #expect(Recipient.ownNumber("020205") == nil)
        #expect(OwnerProfile(name: " Shima ", number: "0788123456").recipient?.name == "Shima")
        let unnamed = try #require(OwnerProfile(name: "", number: "0788123456").recipient)
        #expect(unnamed.name == nil)
        #expect(OwnerProfile(name: "Shima").recipient == nil)
    }

    @Test func aCodeCarriesTheOwnersPhotoID() throws {
        let id = UUID(uuidString: "6F9619FF-8B86-4011-B42D-00C04FC964FF")!
        let recipient = Recipient(name: "Ariane", destination: "0788123456", kind: .phone)
        let link = PaymentQR.link(for: recipient, photoID: id)
        #expect(link.absoluteString.contains("p=6f9619ff-8b86-4011-b42d-00c04fc964ff"))
        let request = try #require(PaymentQR.parse(link.absoluteString))
        #expect(request.photoID == id)
        #expect(request.recipient.destination == "0788123456")
        // Without one, none; and a link from elsewhere never brings one.
        let plain = try #require(PaymentQR.parse(PaymentQR.link(for: recipient).absoluteString))
        #expect(plain.photoID == nil)
        let elsewhere = try #require(PaymentQR.parse("https://example.com/pay?to=0788123456&p=\(id.uuidString)"))
        #expect(elsewhere.photoID == nil)
    }

    @Test func onlyStarHashCodesSayWhoTheyAre() throws {
        let recipient = Recipient(name: "Ariane", destination: "0788123456", kind: .phone)
        #expect(try #require(PaymentQR.parse(PaymentQR.link(for: recipient).absoluteString)).isStarHashCode)
    }

    /// Every other payment code is read, as its number or code alone.
    @Test(arguments: [
        "*182*8*1*020205#",
        "tel:*182*8*1*184522*2500%23",
        "*182*1*1*0788123456#",
        "https://example.com/pay?to=0788123456&name=Someone",
        "0788 123 456",
        "MoMo Pay: 020205",
    ])
    func otherCodesAreReadAsTheirNumberAlone(code: String) throws {
        let request = try #require(PaymentQR.parse(code))
        #expect(!request.isStarHashCode)
        #expect(request.photoID == nil)
    }

    // MARK: While it is typed

    /// A digit more is more of the code, which keeps its length and pays
    /// nobody until the number is whole.
    @Test(arguments: ["0788123456", "0732123456"], ["", "Ariane", "0788 999 888"])
    func aHalfTypedNumberPaysNobody(number: String, name: String) {
        let photo = UUID()
        let saved = Recipient(name: name, destination: number, kind: .phone)
        let whole = PaymentQR.draft(number: number, saved: saved, name: name, photoID: photo)
        #expect(whole.isWhole)
        #expect(whole.text == PaymentQR.link(for: saved, photoID: photo).absoluteString)
        var share = -1.0
        for count in 0..<10 {
            let draft = PaymentQR.draft(number: String(number.prefix(count)), saved: nil, name: name, photoID: photo)
            #expect(draft.share > share)
            share = draft.share
            if name.isEmpty { #expect(abs(share - Double(count) / 10) < 0.0001) }
            #expect(!draft.isWhole)
            #expect(draft.text.utf8.count == whole.text.utf8.count)
            // A name that is itself a number is read as one, as it is in
            // the whole code.
            if Recipient.ownNumber(name) == nil { #expect(PaymentQR.parse(draft.text) == nil) }
        }
    }

    /// The number however it is typed, and nothing for its country code.
    @Test(arguments: [
        ("+", 0), ("+2", 0), ("+250", 0), ("+250 7", 0.2), ("+250 788", 0.4), ("00", 0), ("00250", 0), ("00250788", 0.4),
        ("0", 0.1), ("07", 0.2), ("0788 12", 0.6), ("0688123456", 0.9), ("07881234567890", 0.9),
    ])
    func howeverItIsTyped(typed: String, share: Double) {
        #expect(abs(PaymentQR.draft(number: typed, saved: nil, name: "").share - share) < 0.0001)
    }

    /// Every letter of the name changes it too, with or without a number.
    @Test(arguments: [nil, "0788", "0788123456"])
    func everyLetterCounts(number: String?) {
        var seen: Set<PaymentQR.Draft> = []
        for count in 0...6 {
            let name = String("Ariane".prefix(count))
            let saved = number.flatMap(Recipient.ownNumber).map { Recipient(name: name, destination: $0.destination, kind: .phone) }
            let draft = PaymentQR.draft(number: number, saved: saved, name: name)
            #expect(draft.isWhole == (saved != nil))
            if saved == nil { #expect(seen.allSatisfy { $0.share < draft.share }) }
            seen.insert(draft)
        }
        #expect(Set(seen.map(\.text)).count == 7)
        #expect(Set(seen.map(\.tree)).count == 7)
    }

    /// The number kept is the code until another is typed over it, and a
    /// number that was not kept (the other SIM's) never is.
    @Test func theNumberKeptIsTheCode() {
        let saved = Recipient(name: "Ariane", destination: "0788123456", kind: .phone)
        #expect(PaymentQR.draft(number: nil, saved: saved, name: "Ariane").isWhole)
        #expect(PaymentQR.draft(number: "+250 788 123 456", saved: saved, name: "Ariane").isWhole)
        #expect(PaymentQR.draft(number: "0788 123 45", saved: saved, name: "").share == 0.9)
        let other = PaymentQR.draft(number: "0788999888", saved: saved, name: "Ariane")
        #expect(!other.isWhole)
        #expect(PaymentQR.parse(other.text) == nil)
        #expect(PaymentQR.draft(number: nil, saved: nil, name: "").share == 0)
        // However it was typed, one tree.
        #expect(PaymentQR.draft(number: "+250 788 123 456", saved: saved, name: "Ariane ").tree == OwnerTree(number: "0788123456", name: "Ariane"))
    }
}
