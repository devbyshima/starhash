import AppIntents
import StarHashKit
import SwiftUI

/// The Pay tab: type an amount, tap Pay, pick who gets it on the screen
/// that slides in, and StarHash dials the MoMo code. The system's call
/// prompt, showing the whole code, is the approval; MoMo then asks for the
/// PIN. Pay with nothing typed shakes the amount instead. Balance dials the
/// balance code. Nothing is sent by StarHash itself.
struct PayView: View {
    @Environment(StarHashStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(Paying.self) private var paying
    @Environment(Dialler.self) private var dialler
    @Environment(Owner.self) private var owner
    @Environment(PeopleNearbyService.self) private var peopleNearby
    @Environment(MoneyRequests.self) private var requests
    @Environment(AutoVerify.self) private var autoVerify
    @FeatureFlagged(.peopleNearby) private var peopleNearbyOn
    @AppStorage(Preferences.requestBesidePay) private var requestBesidePay: Bool
    /// Request's sheet: who nearby to ask for the amount typed.
    @State private var isRequesting = false
    /// A request asked of the owner, open to pay or decline.
    @State private var answering: MoneyRequest?
    /// Hold Near's sheet, once Request's has gone.
    @State private var holdingNear: HoldNearRequest?
    /// Hold Near chosen on Request's sheet, opened as it goes.
    @State private var pendingHoldNear: HoldNearRequest?
    /// Request in Bulk, chosen on Request's sheet: opened once that sheet
    /// has gone, as Hold Near is.
    @State private var bulkRequesting: BulkRequestStart?
    @State private var pendingBulk: BulkRequestStart?
    /// Request tapped with auto-verify off: what asks for it first.
    @State private var needsAutoVerify: AutoVerifyRequiredSheet.Feature?
    /// Set Up Auto-verify, chosen on that sheet: the setup opens once it
    /// has gone.
    @State private var pendingAutoVerifySetUp = false
    @State private var setsUpAutoVerify = false
    private var wallet: Recipient.Network { owner.wallet }

    @State private var input = AmountInput()
    /// The recipient picker when it is showing.
    @State private var path: [PayRoute] = []
    /// Who to pay, from Pay Again on a transaction. Pay then dials them
    /// straight away instead of opening the picker.
    @State private var chosenRecipient: Recipient?
    /// The photo a scanned code shares for `chosenRecipient`.
    @State private var chosenPhotoID: UUID?
    /// Whether `chosenRecipient` came from a code other than StarHash's,
    /// which says nothing of who it is: shown as its number alone.
    @State private var chosenIsBare = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Whether a finger is on Pay, for the light through it.
    @GestureState private var payHeld = false
    /// Pay tapped with nothing typed, which shakes the amount.
    @State private var zeroShakes = 0
    @State private var didApplyDebugLaunch = false
    /// The QR scanner, over everything.
    @State private var isScanning = false
    /// The parts' sheet, for a payment `Paying` holds in parts.
    @State private var showsSplit = false
    /// People Nearby, everyone close by on its rings, from the pill.
    @State private var showsNearby = false
    /// The one person nearby, when the pill's tap could not reach them.
    @State private var unreachableNearby: PeopleNearby.Person?
    /// The person nearby `chosenRecipient` is, when chosen on People
    /// Nearby: Pay then asks to bring the phones together.
    @State private var chosenNearby: PeopleNearby.Person?
    /// Bring Phones Together, for `chosenNearby`.
    @State private var bringsPhonesTogether = false

    var body: some View {
        NavigationStack(path: $path) {
            keypadScreen
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: PayRoute.self) { route in
                    switch route {
                    case .recipients(let query):
                        RecipientPickerView(amount: input.value, query: query, nearbyFix: paying.nearbyFix.map(LocationFix.init)) { recipient in
                            pay(recipient)
                        }
                    }
                }
        }
        .dialFailureAlert()
        // Pay Again on a transaction, from the Activity tab, or a
        // StarHash code opened by the Camera.
        .onChange(of: router.payRequest?.id, initial: true) { takePayRequest() }
        // The scanner, asked for by a widget or a link.
        .onChange(of: router.scanRequest, initial: true) {
            if router.takeScanRequest() {
                path = []
                isScanning = true
            }
        }
        // However the sheet goes (Done, Stop Here, a swipe once nothing
        // has gone), the parts not dialled are not sent.
        .sheet(isPresented: $showsSplit, onDismiss: { paying.stop() }) {
            SplitPaymentSheet()
        }
        .sheet(isPresented: $isRequesting, onDismiss: {
            holdingNear = pendingHoldNear
            pendingHoldNear = nil
            bulkRequesting = pendingBulk
            pendingBulk = nil
        }) {
            RequestSheet(amount: input.value) { note in
                pendingHoldNear = HoldNearRequest(amount: input.value, note: note)
                isRequesting = false
            } onBulk: { note in
                pendingBulk = BulkRequestStart(amount: input.value, note: note)
                isRequesting = false
            }
        }
        .sheet(item: $holdingNear) { HoldNearSheet(amount: $0.amount, note: $0.note) }
        .sheet(item: $bulkRequesting) { BulkRequestSheet(amount: $0.amount, note: $0.note) }
        .sheet(item: $needsAutoVerify, onDismiss: {
            guard pendingAutoVerifySetUp else { return }
            pendingAutoVerifySetUp = false
            setsUpAutoVerify = true
        }) { feature in
            AutoVerifyRequiredSheet(feature: feature) { pendingAutoVerifySetUp = true }
        }
        // The setup in full, as onboarding shows it; set up, Request opens
        // on the amount still typed.
        .fullScreenCover(isPresented: $setsUpAutoVerify, onDismiss: {
            if autoVerify.isOn, !input.isZero { isRequesting = true }
        }) {
            NavigationStack {
                AutoVerificationGuide(
                    onClose: { setsUpAutoVerify = false },
                    onLeave: { setsUpAutoVerify = false },
                    onDone: { setsUpAutoVerify = false }
                )
            }
        }
        .sheet(item: $answering) { RequestAnswerSheet(request: $0) }
        // A request's notification, tapped: its sheet, while it still waits.
        .onChange(of: router.answerRequestID, initial: true) { _, id in
            guard let id else { return }
            router.answerRequestID = nil
            guard let request = requests.request(id: id), request.status == .waiting else { return }
            path = []
            answering = request
        }
        .unreachableAlert($unreachableNearby)
        .fullScreenCover(isPresented: $showsNearby) {
            PeopleNearbyRadar { request, person in
                take(request)
                chosenNearby = person
            }
        }
        .sheet(isPresented: $bringsPhonesTogether) {
            if let chosenRecipient, let chosenNearby {
                BringPhonesTogetherSheet(person: chosenNearby, recipient: chosenRecipient, amount: input.value) {
                    pay(chosenRecipient)
                }
            }
        }
        .fullScreenCover(isPresented: $isScanning) {
            QRScannerView { request in
                isScanning = false
                take(request)
            }
        }
        .onChange(of: path) { _, path in
            // Back from the picker without paying: its fix is dropped. Not
            // when Pay Again just chose someone, whose fix is under way.
            if path.isEmpty, chosenRecipient == nil {
                paying.forgetPlace()
            }
            router.setHidesTabBar(!path.isEmpty, on: .pay)
        }
        // Whoever replaces or clears the keypad's person, they are no
        // longer the one chosen nearby.
        .onChange(of: chosenRecipient == nil) { _, cleared in
            if cleared { chosenNearby = nil }
        }
        .onAppear(perform: applyDebugLaunch)
        .task {
            await PayShaders.prepare()
            // The confirmation sheets' wave, ahead of its first play.
            await DistortionWave.prepare()
        }
        #if DEBUG
        .task {
            guard let typed = PayDebug.typed else { return }
            try? await Task.sleep(for: .seconds(1.5))
            for digit in typed.compactMap(\.wholeNumberValue) {
                _ = press(.digit(digit))
                try? await Task.sleep(for: .seconds(0.45))
            }
            for _ in typed {
                _ = press(.delete)
                try? await Task.sleep(for: .seconds(0.3))
            }
        }
        // -payShake: Pay tapped with nothing typed, three times from 1.5s,
        // about as far apart as in the reference, to record the shake.
        .task {
            guard PayDebug.shakes else { return }
            try? await Task.sleep(for: .seconds(1.5))
            for _ in 0..<3 {
                next()
                try? await Task.sleep(for: .seconds(0.77))
            }
        }
        #endif
    }

    private var keypadScreen: some View {
        VStack(spacing: 0) {
            header

            Spacer(minLength: 12)
            PayAmountDisplay(amount: input.value, shakes: zeroShakes, onPaste: paste)
            Spacer(minLength: 12)

            // The amount sits midway between the top bar and the wallet;
            // the wallet, keypad and buttons stack at the bottom, as in a
            // payment app's keypad screen.
            WalletPill()
                .padding(.bottom, 14)

            // Up to 332pt, four rows of about 83, so keys grow to thumb size
            // and the amount keeps the space above.
            PayKeypad(onKey: press, canClear: !input.isZero)
                .frame(maxHeight: 332)
                .padding(.horizontal, 8)
                // Takes its full height before the spacers around the
                // amount share what is left, so the keys never move as the
                // amount changes size.
                .layoutPriority(1)

            // Over the tab bar.
            buttons
                .padding(.horizontal, StarHashMetrics.screenPadding)
                .padding(.top, 16)
                .padding(.bottom, 4)
        }
        .starhashTabBarClearance()
        .starhashReadableWidth(StarHashMetrics.narrowReadableWidth)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.starhashPayBackground.ignoresSafeArea())
        .environment(\.starhashGlassTint, .payGlassTint)
        .environment(\.starhashOnPay, true)
    }

    // MARK: Pieces

    /// The bar over the keypad, after the owner's reference. Everyone's
    /// keypad: Buy on the left, the scanner on the right, and in the middle
    /// Pay's pill: a request waiting for the owner, a tap on which opens it,
    /// or else someone nearby, a tap on which makes the keypad theirs.
    /// Someone's keypad (chosen by the pill, a scanned code or Pay Again):
    /// their face over "Pay Ariane" in the middle and a close button on the
    /// left that makes it everyone's again.
    private var header: some View {
        PageBar {
            ZStack {
                if let chosenRecipient {
                    StarHashCircleButton("xmark", label: String(starhash: "Remove \(chosenName(chosenRecipient))")) {
                        withAnimation(.smooth(duration: 0.35)) { self.chosenRecipient = nil }
                    }
                    .transition(.blurReplace)
                } else {
                    PayBuySwitcher(page: .pay)
                        .transition(.blurReplace)
                }
            }
        } center: {
            ZStack {
                if let chosenRecipient {
                    PayRecipientHeading(recipient: chosenRecipient, photoID: chosenPhotoID, isBare: chosenIsBare)
                        .transition(.blurReplace.combined(with: .scale(0.85, anchor: .top)))
                } else if peopleNearbyOn, !requests.waitingForOwner.isEmpty {
                    // Someone asked the owner to pay: ahead of anyone
                    // nearby, until it is answered.
                    RequestPill(requests: requests.waitingForOwner) { answering = $0 }
                        .transition(.blurReplace)
                } else if peopleNearbyOn, !peopleNearby.found.people.isEmpty {
                    PeopleNearbyPill { openNearby() }
                        .transition(.blurReplace)
                }
            }
        } trailing: {
            ScanButton { isScanning = true }
        }
    }

    /// Who the keypad is for, as its heading and close button name them.
    private func chosenName(_ recipient: Recipient) -> String {
        chosenIsBare ? recipient.formattedDestination : recipient.shownName
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            if peopleNearbyOn && requestBesidePay {
                requestButton
            } else {
                balanceButton
            }

            // Never greyed out: with nothing typed it looks as always, and
            // a tap shakes the amount, as in the reference. It then beats
            // twice like a heartbeat, on purpose: the press, then the
            // shake's own softer tap on its widest swing (PayAmountDisplay).
            Button("Pay") { next() }
                .buttonStyle(.starhashPrimaryOnPay)
                // Held, as in the reference: light streaming through the
                // button, with nothing drawn under the finger.
                .overlay {
                    if !reduceMotion { PayPressOverlay(isPressed: payHeld) }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0).updating($payHeld) { _, held, _ in
                        held = true
                    }
                )
        }
    }

    /// Request, in Balance's place while People Nearby is on (Settings,
    /// Beside Pay, can put Balance back). With nothing typed it shakes the
    /// amount, as Pay does.
    private var requestButton: some View {
        Button {
            guard !input.isZero else {
                zeroShakes += 1
                AccessibilityNotification.Announcement(String(starhash: "Type an amount first")).post()
                return
            }
            // A request is marked paid from the wallet's SMS, so asking
            // needs auto-verify on.
            guard autoVerify.isOn else {
                needsAutoVerify = .requests
                return
            }
            isRequesting = true
        } label: {
            Text("Request")
                .starhashFont(18, weight: .semibold, relativeTo: .body)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Color.starhashPrimaryText)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(minHeight: StarHashMetrics.primaryButtonHeight)
                .contentShape(Capsule())
                .modifier(BalanceSurface())
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var balanceButton: some View {
            // The system asks before it calls, so Balance needs no prompt
            // of its own.
            Button {
                dialler.dial(USSD.balance(for: wallet)) {
                    // Check Balance, as if run from Siri, so Siri Suggestions
                    // and Spotlight learn when the owner checks: App Intents
                    // only donates what the system runs, never a tap here.
                    Task { try? await IntentDonationManager.shared.donate(intent: CheckBalanceIntent()) }
                }
            } label: {
                Text("Balance")
                    // At accessibility sizes shrunk a little rather than
                    // broken across two lines.
                    .starhashFont(18, weight: .semibold, relativeTo: .body)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(Color.starhashPrimaryText)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: StarHashMetrics.primaryButtonHeight)
                    .contentShape(Capsule())
                    .modifier(BalanceSurface())
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityHint("Dials \(USSD.balance(for: wallet))")
    }

    // MARK: Actions

    private func press(_ key: AmountInput.Key) -> Bool {
        var next = input
        let changed = next.apply(key)
        if changed {
            withAnimation(.snappy(duration: 0.25)) { input = next }
        }
        return changed
    }

    /// Text pasted on the amount: an amount takes the keypad's place, its
    /// digits rolling in as typed ones do; anything else (a phone number,
    /// words) leaves the amount as it was, with the shake.
    private func paste(_ text: String) {
        guard let pasted = AmountInput(pasted: text) else {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            zeroShakes += 1
            return
        }
        guard pasted.value != input.value else { return }
        TapHaptic.play()
        withAnimation(.snappy(duration: 0.35)) { input = pasted }
    }

    /// Pay: the recipient picker, or dialling the chosen recipient. With
    /// nothing typed, the amount shakes.
    private func next() {
        guard !input.isZero else {
            zeroShakes += 1
            // An announcement takes a plain `String`, so it is looked up here.
            AccessibilityNotification.Announcement(String(starhash: "Type an amount first")).post()
            return
        }
        if let chosenRecipient {
            // Someone chosen nearby, on an iPhone that can tell how near:
            // the payment goes as the phones touch.
            if chosenNearby != nil, HoldNear.shared.isAvailable {
                paying.prepare()
                bringsPhonesTogether = true
            } else {
                pay(chosenRecipient)
            }
        } else {
            openPicker()
        }
    }

    private func openPicker(query: String = "") {
        paying.prepare()
        path = [.recipients(query: query)]
    }

    /// The recipient waits under the amount, and Pay dials them.
    private func takePayRequest() {
        guard let request = router.takePayRequest() else { return }
        path = []
        // Pay Again, or StarHash's own link opened from the Camera: both
        // know who they are paying.
        take(PaymentRequest(recipient: request.recipient, amount: request.amount, photoID: request.photoID, isStarHashCode: true))
    }

    /// The pill, tapped: People Nearby, or with only one person nearby,
    /// straight to them, as a tap on them there would, with nobody else to
    /// choose from.
    private func openNearby() {
        let people = peopleNearby.found.people
        guard people.count == 1, let person = people.first else {
            showsNearby = true
            return
        }
        Task {
            if let recipient = await peopleNearby.reach(person) {
                take(PaymentRequest(recipient: recipient, photoID: person.photoID, isStarHashCode: true))
                chosenNearby = person
            } else {
                unreachableNearby = person
            }
        }
    }

    /// Who a scanned code (or Pay Again) says to pay: chosen under the
    /// amount, with the amount typed in when the code asks for one, so Pay
    /// dials them without the recipient screen.
    private func take(_ request: PaymentRequest) {
        // Skipping the picker: locate now, while StarHash is still in
        // front, so the fix is in hand when Pay is tapped.
        paying.prepare()
        chosenNearby = nil
        withAnimation(.smooth(duration: 0.4)) {
            chosenRecipient = request.recipient
            chosenPhotoID = request.photoID
            chosenIsBare = !request.isStarHashCode
            if let amount = request.amount { input = AmountInput(value: amount) }
        }
        if request.amount == nil {
            let who = request.isStarHashCode ? request.recipient.shownName : request.recipient.formattedDestination
            AccessibilityNotification.Announcement(String(starhash: "Paying \(who). Type an amount.")).post()
        }
    }

    /// Pays through `Paying`, which records the payment and dials it, and
    /// goes back to the keypad. The amount stays, as in the call prompt's
    /// wake: a call cancelled there can be dialled again, and that retry is
    /// the same pending payment rather than a second one. A payment
    /// `Paying` holds in parts opens their sheet once the picker has gone.
    private func pay(_ recipient: Recipient) {
        let outcome = paying.pay(input.value, to: recipient)
        guard outcome != .refused else { return }
        withAnimation(.smooth(duration: 0.25)) { chosenRecipient = nil }
        path = []
        if outcome == .split {
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                showsSplit = true
            }
        }
    }

    // MARK: Debug

    private func applyDebugLaunch() {
        #if DEBUG
        guard !didApplyDebugLaunch else { return }
        didApplyDebugLaunch = true
        if let amount = PayDebug.amount { input = AmountInput(value: amount) }
        if let recipient = PayDebug.chosenRecipient(in: store) { chosenRecipient = recipient }
        if PayDebug.opensPicker {
            openPicker(query: PayDebug.query ?? "")
        }
        if DebugLaunch.arguments.contains("-payScan") { isScanning = true }
        // -payTap <seconds>: Pay tapped after this long (with -peopleNearbyPick
        // and -holdNear, Bring Phones Together).
        if let delay = DebugLaunch.value(after: "-payTap").flatMap(Double.init) {
            Task {
                try? await Task.sleep(for: .seconds(delay))
                next()
            }
        }
        // -requestAnswer: with -requests, the sheet of the request waiting
        // for the owner, as its card or notification opens it.
        if DebugLaunch.arguments.contains("-requestAnswer") {
            Task {
                try? await Task.sleep(for: .seconds(1))
                answering = requests.waitingForOwner.first
            }
        }
        // -payRequest: Request's sheet; -tapRequest [state]: Hold Near's,
        // over Pay, after a moment, as -paySplit does: a sheet the root
        // opens at launch would otherwise take its place.
        if DebugLaunch.arguments.contains("-payRequest") { isRequesting = true }
        // -payBulkRequest: Request in Bulk's sheet, after a moment.
        if DebugLaunch.arguments.contains("-payBulkRequest") {
            Task {
                try? await Task.sleep(for: .seconds(1))
                bulkRequesting = BulkRequestStart(amount: PayDebug.amount ?? 5_000, note: DebugLaunch.value(after: "-tapRequestNote"))
            }
        }
        if TapToRequestDebug.opensHoldNear {
            Task {
                try? await Task.sleep(for: .seconds(1))
                holdingNear = HoldNearRequest(amount: PayDebug.amount ?? 5_000, note: DebugLaunch.value(after: "-tapRequestNote"))
            }
        }
        // -paySplit: Split large payments on (StarHashApp) and Pay tapped
        // on the chosen recipient, for the parts' sheet (with an amount
        // that saves).
        if DebugLaunch.arguments.contains("-paySplit") {
            Task {
                try? await Task.sleep(for: .seconds(1))
                next()
            }
        }
        #endif
    }
}

/// Balance's capsule: clear Liquid Glass with no tint, as the header
/// buttons wear it (only sheets are tinted glass), lit by a press. Before
/// iOS 26, the fallback material.
private struct BalanceSurface: ViewModifier {
    func body(content: Content) -> some View {
        content.starhashGlass(in: Capsule(), interactive: true, tint: .clear)
    }
}

/// The scanner's button at the top right of Pay, in the round glass the
/// other header buttons wear.
private struct ScanButton: View {
    let action: () -> Void

    var body: some View {
        SwapGlassButton(symbol: "qrcode", label: "Scan a QR code", action: action)
    }
}

/// A request held out with Hold Near: the amount typed and the note.
private struct HoldNearRequest: Identifiable {
    let id = UUID()
    let amount: Int
    let note: String?
}

/// Request in Bulk's sheet to open: the amount typed, as everyone's to
/// start with, and the note.
private struct BulkRequestStart: Identifiable {
    let id = UUID()
    let amount: Int
    let note: String?
}

/// The screens Pay pushes.
private enum PayRoute: Hashable {
    /// The recipient picker, searching for `query`.
    case recipients(query: String)
}

/// Whose keypad it is, at the top of Pay, after the owner's reference: their
/// face over "Pay Ariane". A photo saved in Contacts comes first, then the
/// one their code or their phone shared, then their tile. One from a code
/// other than StarHash's is its number or code alone, with no face: the
/// code says nothing more.
private struct PayRecipientHeading: View {
    let recipient: Recipient
    /// Their photo on StarHash's server, when their code shared one.
    var photoID: UUID?
    var isBare = false

    @State private var sharedPhoto: UIImage?

    @AppStorage(Preferences.enableContacts) private var enableContacts: Bool
    private var contacts: PayContacts { .shared }

    private static let face: CGFloat = 40

    var body: some View {
        VStack(spacing: 6) {
            let contactPhoto = enableContacts ? contacts.photoContactID(for: recipient) : nil
            if !isBare {
                Group {
                    if contactPhoto == nil, let sharedPhoto {
                        RecipientTile(tile: .image(sharedPhoto), size: Self.face)
                    } else {
                        RecipientTile(tile: .for(recipient, photoContactID: contactPhoto), size: Self.face)
                    }
                }
                .frame(height: 44)
            }
            Text("Pay \(isBare ? recipient.formattedDestination : recipient.shownName)")
                .font(.starhash(.subheadline, weight: .semibold))
                .foregroundStyle(Color.payPrimaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(minHeight: isBare ? 44 : nil)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        // The photo, when the number or code is saved in Contacts.
        .task(id: enableContacts) {
            if enableContacts { await contacts.loadIfAllowed() }
        }
        // The photo their code shared, when it shared one.
        .task(id: photoID) {
            sharedPhoto = nil
            guard let photoID else { return }
            #if DEBUG
            // -peopleNearby: the sample's photo, with no server to fetch it from.
            if let sample = PeopleNearbyDebug.photo(for: photoID) {
                sharedPhoto = sample
                return
            }
            #endif
            sharedPhoto = await StarHashCloud.photo(photoID)
        }
    }
}
