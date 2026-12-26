import CoreImage.CIFilterBuiltins
import StarHashKit
import SwiftUI
import UIKit

/// The owner's code as an image to share, StarHash's own: the modules as
/// rounded near-black dots on white, the three corner squares rounded, and
/// the StarHash mark in the near black on a white tile in the middle. Error correction H leaves a third of the code
/// to spare, far more than the mark covers, so any scanner still reads it.
enum QRCodeImage {
    /// The code as a square image `side` pixels wide, a quiet zone of four
    /// modules round it, or nil if it would not encode. `clear` leaves out
    /// the white behind it, so the sheet it sits on shows through; `onDark`
    /// draws the modules and the mark in white, for a dark sheet, on
    /// nothing too.
    static func image(for text: String, side: CGFloat = 1024, clear: Bool = false, onDark: Bool = false) -> UIImage? {
        let clear = clear || onDark
        guard let modules = QRModules(text: text, correction: "H") else { return nil }
        let count = modules.count
        let quiet = 4
        let module = side / CGFloat(count + quiet * 2)
        let origin = CGFloat(quiet) * module
        let ink = onDark ? UIColor.white : UIColor(red: 23 / 255, green: 23 / 255, blue: 23 / 255, alpha: 1)

        // The mark's tile: about a quarter of the code across, on whole
        // modules, an odd number so it sits dead centre.
        var tileModules = Int((Double(count) * 0.26).rounded())
        if tileModules % 2 == 0 { tileModules += 1 }
        let tileStart = (count - tileModules) / 2
        let tileRange = tileStart..<(tileStart + tileModules)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = !clear
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            let cg = context.cgContext
            if !clear {
                UIColor.white.setFill()
                cg.fill(CGRect(x: 0, y: 0, width: side, height: side))
            }

            // The modules, leaving out the corner squares (drawn whole
            // below) and the mark's tile.
            ink.setFill()
            for row in 0..<count {
                for column in 0..<count where modules.isDark(row: row, column: column) {
                    if modules.isFinder(row: row, column: column) { continue }
                    if tileRange.contains(row), tileRange.contains(column) { continue }
                    let rect = CGRect(
                        x: origin + CGFloat(column) * module,
                        y: origin + CGFloat(row) * module,
                        width: module,
                        height: module
                    ).insetBy(dx: module * 0.06, dy: module * 0.06)
                    UIBezierPath(roundedRect: rect, cornerRadius: module * 0.32).fill()
                }
            }

            // The three corner squares: a rounded ring and a rounded eye.
            for (row, column) in [(0, 0), (0, count - 7), (count - 7, 0)] {
                let outer = CGRect(x: origin + CGFloat(column) * module, y: origin + CGFloat(row) * module, width: module * 7, height: module * 7)
                let ring = UIBezierPath(roundedRect: outer, cornerRadius: module * 2)
                ring.append(UIBezierPath(roundedRect: outer.insetBy(dx: module, dy: module), cornerRadius: module * 1.3).reversing())
                ink.setFill()
                ring.fill()
                UIBezierPath(roundedRect: outer.insetBy(dx: module * 2, dy: module * 2), cornerRadius: module).fill()
            }

            // The mark on its tile.
            let tile = CGRect(
                x: origin + CGFloat(tileStart) * module,
                y: origin + CGFloat(tileStart) * module,
                width: CGFloat(tileModules) * module,
                height: CGFloat(tileModules) * module
            ).insetBy(dx: module * 0.3, dy: module * 0.3)
            if !clear {
                UIColor.white.setFill()
                UIBezierPath(roundedRect: tile, cornerRadius: tile.width * 0.24).fill()
            }
            let mark = StarHashMarkShape().path(in: tile.insetBy(dx: tile.width * 0.13, dy: tile.width * 0.13)).cgPath
            cg.addPath(mark)
            cg.setFillColor(ink.cgColor)
            cg.fillPath()
        }
    }
}

/// What a code is shared as: the image, with the link in its message.
struct MyCodeShareButton: View {
    let recipient: Recipient

    var body: some View {
        // The picture is drawn when Share is tapped, from the code as it is
        // then, rather than at every letter of the name (1024 pixels each).
        let code = CodePicture(text: PaymentQR.link(for: recipient, photoID: AppEnvironment.serverSync.sharedPhotoID).absoluteString)
        ShareLink(
            item: code,
            message: Text("Pay me with StarHash: \(recipient.formattedDestination)"),
            preview: SharePreview("My StarHash code", image: code)
        ) {
            Text("Share Code")
        }
    }
}

/// The owner's code as a PNG (`QRCodeImage`), drawn only once it is shared.
private struct CodePicture: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { picture in
            guard let data = QRCodeImage.image(for: picture.text)?.pngData() else {
                throw CocoaError(.fileWriteUnknown)
            }
            return data
        }
    }
}

/// The scanner's My Code: the owner's code on the sheet itself, which a tap
/// stands up as the voxel tree, with Share under it; or, before they have
/// given their number, the fields for it, the code filling in as they type.
struct MyCodeSheet: View {
    @Environment(Owner.self) private var owner
    @State private var height: CGFloat = 0
    @State private var typing = CodeTyping()

    private var recipient: Recipient? { owner.codeRecipient }

    var body: some View {
        VStack(spacing: 18) {
            SheetHeader("My Code")
            // Small until the number is in, so the fields fit over the
            // keyboard under it.
            OwnerCodeView(typing: typing)
                .frame(maxWidth: recipient != nil ? 320 : 168)
            if let recipient {
                MyCodeShareButton(recipient: recipient)
                    .buttonStyle(.sheetPrimary)
            } else {
                ProfileFields(onSheet: true, typing: $typing)
            }
        }
        .animation(.smooth(duration: 0.3), value: recipient == nil)
        // The fields go once the number is in, and the keyboard with them.
        .onChange(of: recipient == nil) { typing.field = nil }
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .sheetHeight($height)
        .sheetGlass(detents: [.height(max(height, 200) + 8)])
    }
}

/// The name and number fields, as onboarding, Profile and My Code show
/// them: the number checked as it is typed, and kept (`Owner`) once whole.
struct ProfileFields: View {
    /// In a sheet's card rather than on the page.
    var onSheet = false
    /// On clear Liquid Glass, as onboarding's screens are.
    var onGlass = false
    /// The name's field too; Profile types the name large in its header.
    var showsName = true
    /// The number in the middle of its field, with no symbol, as Profile
    /// sets everything down the middle.
    var centred = false
    /// The other SIM's number beside it, on Profile when the owner has two.
    var showsOtherSIM = false
    /// Told what is typed, for the code beside it (`OwnerCodeView`).
    var typing: Binding<CodeTyping>?

    @Environment(Owner.self) private var owner
    @FocusState private var focus: Field?
    @State private var draftNumber = ""
    @State private var draftOther = ""

    private var name: Binding<String> {
        Binding(get: { owner.name }, set: { owner.setName($0) })
    }

    private enum Field { case name, number, other }

    private var otherProblem: String? { owner.problem(withOtherNumber: draftOther)?.message }

    private var problem: String? { owner.problem(withNumber: draftNumber)?.message }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsName {
            field(
                "Your name",
                text: name,
                prompt: "Name (optional)",
                symbol: "person.fill"
            )
            .focused($focus, equals: .name)
            .textContentType(.name)
            .textInputAutocapitalization(.words)
            .submitLabel(.next)
            .onSubmit { focus = .number }
            .modifier(ProfileFieldBackground(onSheet: onSheet, outlined: centred, onGlass: onGlass))
            }

            // With two SIMs, both numbers side by side in one capsule, a
            // line between them.
            if showsOtherSIM {
                HStack(spacing: 0) {
                    numberField
                    Rectangle()
                        .fill(Color.sheetDivider)
                        .frame(width: 1, height: 28)
                    otherField
                }
                .modifier(ProfileFieldBackground(onSheet: onSheet, outlined: centred, onGlass: onGlass))
            } else {
                numberField
                    .modifier(ProfileFieldBackground(onSheet: onSheet, outlined: centred, onGlass: onGlass))
            }

            if let problem {
                problemText(problem)
            }
            if let otherProblem {
                problemText(otherProblem)
            }
        }
        .animation(.smooth(duration: 0.2), value: problem)
        .animation(.smooth(duration: 0.2), value: otherProblem)
        .onChange(of: focus) { _, focus in
            guard let typing else { return }
            // Profile's own name field says when it has the keyboard.
            if focus == nil, !showsName, typing.wrappedValue.field == .name { return }
            withAnimation(.smooth(duration: 0.35)) { typing.wrappedValue.field = focus.map { $0 == .name ? .name : .number } }
        }
        .sensoryFeedback(.error, trigger: owner.isDefaultNumber(draftOther) || owner.isOtherNumber(draftNumber)) { _, repeated in repeated }
        .onAppear {
            if draftNumber.isEmpty, let saved = owner.defaultSIM { draftNumber = saved.formattedDestination }
            if draftOther.isEmpty, let saved = owner.otherSIM { draftOther = saved.formattedDestination }
        }
        // Another default SIM chosen on Pay or in Settings trades the two
        // numbers; the fields follow.
        .onChange(of: owner.defaultSIM?.destination ?? "") { _, saved in draftNumber = Self.draft(draftNumber, following: saved) }
        .onChange(of: owner.otherSIM?.destination ?? "") { _, saved in draftOther = Self.draft(draftOther, following: saved) }
    }

    private var numberField: some View {
        field(
            "Your number",
            text: $draftNumber,
            prompt: "07X XXX XXXX",
            symbol: "phone.fill"
        )
        .focused($focus, equals: .number)
        .keyboardType(.phonePad)
        .textContentType(.telephoneNumber)
        .onChange(of: draftNumber) { old, typed in
            // Kept only once it is a number the code can carry. The whole
            // number is in and it is right: the number pad, which has no
            // return key, goes by itself.
            if owner.setNumber(typed), Recipient.ownNumber(old) == nil, problem == nil { dismissKeyboard() }
            typing?.wrappedValue.number = typed
        }
    }

    private var otherField: some View {
        field(
            "Other SIM",
            text: $draftOther,
            prompt: "Other SIM",
            symbol: "simcard.fill"
        )
        .focused($focus, equals: .other)
        .keyboardType(.phonePad)
        .textContentType(.telephoneNumber)
        .onChange(of: draftOther) { old, typed in
            if owner.setOtherNumber(typed), Recipient.ownNumber(old) == nil { dismissKeyboard() }
        }
    }

    /// The field's text once its saved number has changed: the new number,
    /// spaced, unless the text already is it (it was typed here), or
    /// nothing when the number was cleared.
    private static func draft(_ draft: String, following saved: String) -> String {
        guard let number = Recipient.ownNumber(saved) else {
            return saved.isEmpty && Recipient.ownNumber(draft) != nil ? "" : draft
        }
        return Recipient.ownNumber(draft)?.destination == number.destination ? draft : number.formattedDestination
    }

    private func problemText(_ problem: String) -> some View {
        Text(problem)
            .font(.starhash(.footnote))
            .foregroundStyle(Color.starhashDestructive)
            .padding(.horizontal, 6)
            .transition(.opacity)
    }

    /// Whichever field has the keyboard lets it go.
    private func dismissKeyboard() {
        focus = nil
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func field(_ label: String, text: Binding<String>, prompt: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            if !centred {
                Image(symbol: symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.starhashSecondaryText)
                    .frame(width: 22)
                    .accessibilityHidden(true)
            }
            TextField(text: text, prompt: Text(catalog: prompt).foregroundStyle(Color.starhashTertiaryText)) {
                Text(catalog: label)
            }
            .starhashFont(17, weight: .medium, relativeTo: .body)
            .foregroundStyle(Color.starhashPrimaryText)
            .multilineTextAlignment(centred ? .center : .leading)
            .accessibilityLabel(Text(catalog: label))
        }
        // Two numbers side by side share the width, so each keeps a
        // little less to either side.
        .padding(.horizontal, showsOtherSIM ? 10 : 18)
        .frame(minHeight: StarHashMetrics.primaryButtonHeight)
    }
}

/// A field's box: a sheet's card in a sheet; on Profile, outlined as
/// Settings' cards and a transaction's details are (a line round it, the
/// page's colour inside); on onboarding, glass; elsewhere on a page, the
/// cards' solid fill.
private struct ProfileFieldBackground: ViewModifier {
    let onSheet: Bool
    var outlined = false
    var onGlass = false

    func body(content: Content) -> some View {
        if onSheet {
            content.sheetCard(radius: 29)
        } else if onGlass {
            content.onboardingGlass(in: Capsule(), interactive: true)
        } else if outlined {
            content.starhashOutlinedTile(in: Capsule())
        } else {
            content.starhashContainer(.starhashCard, in: Capsule())
        }
    }
}

extension NumberProblem {
    /// Said under the number's field, on Profile and in Settings.
    var message: String {
        switch self {
        case .notRwandanMobile:
            String(starhash: "Enter a Rwandan mobile number: 078, 079, 072 or 073.")
        case .otherSIMsNumber:
            String(starhash: "This is your other SIM's number.")
        case .defaultSIMsNumber:
            String(starhash: "This is your first SIM's number.")
        case .otherCarrier(let network, let wallet):
            String(starhash: "That is an \(network.name) number; you pay with \(wallet.walletName).")
                + " " + String(starhash: "Change your wallet, or set Two SIMs in Settings.")
        }
    }
}
