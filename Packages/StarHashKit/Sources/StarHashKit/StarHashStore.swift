import Foundation
import Observation

/// Every transaction, kept as one JSON file on the device. The app, its
/// App Intents and its views all share one instance (`AppEnvironment.store`).
@MainActor
@Observable
public final class StarHashStore {
    /// Newest first.
    public private(set) var transactions: [Transaction] = []

    /// Bumped whenever the locations are wiped (Nearby turned off, Delete
    /// All Data), so a `PlaceTicket` taken before a wipe is stale.
    @ObservationIgnored private var locationsGeneration = 0

    /// Where the transactions are kept (`TransactionFile`); nil keeps them
    /// in memory alone.
    @ObservationIgnored private let file: (any TransactionFile)?

    /// The owner's own numbers, read afresh each time a payment or message
    /// comes in (the app reads them from its settings): money between them
    /// is filed as `ownAccounts`.
    @ObservationIgnored public var ownAccounts: @MainActor () -> OwnAccounts? = { nil }

    /// `ownAccounts` when `counterparty` is one of the owner's own numbers.
    private func ownCategory(for counterparty: Recipient) -> String? {
        ownAccounts()?.owns(counterparty) == true ? TransactionCategory.ownAccounts.rawValue : nil
    }

    /// False while the file exists but could not be read: a Shortcuts
    /// automation can wake the app while the phone is still locked after a
    /// restart, when the file is sealed. Writing then would replace a
    /// history the store never saw, so changes stay in memory until the
    /// file reads again and they are merged into it.
    @ObservationIgnored private var hasReadFile = true

    /// The wallet messages applied while the file was sealed, in order,
    /// with when each came. The store saw none of the history then, so a
    /// message for a payment dialled before the restart could only be added
    /// beside it; once the file reads, they are applied again over the
    /// whole history, and confirm that payment instead.
    @ObservationIgnored private var sealedMessages: [(message: WalletMessage, receivedAt: Date)] = []
    /// What those messages added while sealed, set aside when they are
    /// applied again.
    @ObservationIgnored private var sealedAdditions: Set<UUID> = []

    /// `file` nil keeps everything in memory and saves nothing (previews,
    /// most tests).
    public init(file: (any TransactionFile)?) {
        self.file = file
        reloadFromDisk()
    }

    /// The transactions as one JSON file at `fileURL`; nil keeps them in
    /// memory.
    public convenience init(fileURL: URL?) {
        self.init(file: fileURL.map { JSONTransactionFile(url: $0) })
    }

    /// Where the app keeps its transactions.
    public static var defaultFileURL: URL { JSONTransactionFile.standardURL }

    // MARK: Reading

    public func transaction(id: UUID) -> Transaction? {
        transactions.first { $0.id == id }
    }

    /// People and merchants paid, most recent first, one entry each. Only
    /// ones StarHash can dial again: a merchant read from an SMS without
    /// its code is left out.
    public func recentRecipients(limit: Int = 10) -> [Recipient] {
        var seen = Set<Recipient.Identity>()
        var result: [Recipient] = []
        for t in transactions where t.direction == .outgoing && t.counterparty.isPayable {
            if seen.insert(t.counterparty.identity).inserted { result.append(t.counterparty) }
            if result.count == limit { break }
        }
        return result
    }

    /// Outgoing totals to one destination this calendar year.
    public func yearToDate(for recipient: Recipient, now: Date = .now, calendar: Calendar = .current) -> (amount: Int, count: Int) {
        let year = calendar.component(.year, from: now)
        let matching = transactions.filter {
            $0.direction == .outgoing && $0.status != .failed
                && $0.counterparty.kind == recipient.kind
                && $0.counterparty.destination == recipient.destination
                && calendar.component(.year, from: $0.date) == year
        }
        return (matching.reduce(0) { $0 + $1.amount }, matching.count)
    }

    // MARK: Writing

    public func add(_ transaction: Transaction) {
        transactions.append(transaction)
        sortAndSave()
    }

    public func delete(id: UUID) {
        transactions.removeAll { $0.id == id }
        save()
    }

    public func deleteAll() {
        transactions.removeAll()
        save()
    }

    /// Adds the transactions this store does not have yet (Import), by id,
    /// and by carrier reference for one logged on both phones from the same
    /// message, and saves once. Returns how many it added.
    @discardableResult
    public func merge(_ incoming: [Transaction]) -> Int {
        var ids = Set(transactions.map(\.id))
        let references = Set(transactions.compactMap(\.reference))
        var added = 0
        for transaction in incoming where ids.insert(transaction.id).inserted {
            if let reference = transaction.reference, references.contains(reference) { continue }
            transactions.append(transaction)
            added += 1
        }
        if added > 0 { sortAndSave() }
        return added
    }

    /// Every transaction's location removed, for turning Nearby off.
    public func clearLocations() {
        locationsGeneration += 1
        guard transactions.contains(where: { $0.location != nil }) else { return }
        for i in transactions.indices { transactions[i].location = nil }
        save()
    }

    /// Everything this store keeps, gone: its transactions, its file, and
    /// any damaged copies set aside beside it. For "Delete All Data".
    public func eraseAll() {
        locationsGeneration += 1
        transactions.removeAll()
        sealedMessages = []
        sealedAdditions = []
        file?.erase()
    }

    /// How long after dialling the same payment again counts as a retry.
    public static let retryWindow: TimeInterval = 5 * 60

    /// A payment just dialled from StarHash, pending until its SMS arrives.
    ///
    /// The amount stays on Pay's keypad after dialling, so a call cancelled
    /// at the system prompt can be dialled again. A pending payment from
    /// StarHash to the same recipient for the same amount, dialled less
    /// than `retryWindow` ago, is taken to be that retry: it moves to `date`
    /// instead of a second one being added. It has no fee until the SMS
    /// confirming it gives one. `wallet` is the wallet it was dialled with.
    ///
    /// A part of a split payment (`split`) is its own payment, though the
    /// parts before it went to the same recipient for the same amount a
    /// minute ago: only that part, still pending, dialled again is its
    /// retry, however long after.
    @discardableResult
    public func recordPayment(
        to recipient: Recipient,
        amount: Int,
        date: Date = .now,
        location: Transaction.Coordinate? = nil,
        wallet: Recipient.Network? = nil,
        split: Transaction.Split? = nil
    ) -> Transaction {
        let retryWindow = Self.retryWindow
        if let index = transactions.firstIndex(where: {
            guard $0.status == .pending, $0.source == .app, $0.direction == .outgoing, $0.split == split else { return false }
            if split != nil { return true }
            return $0.amount == amount && $0.counterparty.kind == recipient.kind
                && $0.counterparty.destination == recipient.destination
                && date.timeIntervalSince($0.date) >= 0 && date.timeIntervalSince($0.date) < retryWindow
        }) {
            var retry = transactions[index]
            retry.date = date
            if retry.counterparty.name == nil { retry.counterparty.name = recipient.name }
            if let location { retry.location = location }
            if let wallet { retry.wallet = wallet }
            transactions[index] = retry
            sortAndSave()
            return retry
        }
        var transaction = Transaction(
            direction: .outgoing, counterparty: recipient, amount: amount,
            date: date, status: .pending, source: .app, location: location, wallet: wallet,
            split: split
        )
        transaction.category = ownCategory(for: recipient)
        add(transaction)
        return transaction
    }

    /// Every part dialled of the split payment `id`, first part first.
    public func parts(ofSplit id: UUID) -> [Transaction] {
        transactions
            .filter { $0.split?.id == id }
            .sorted { ($0.split?.part ?? 0, $0.date) < ($1.split?.part ?? 0, $1.date) }
    }

    // MARK: By hand

    /// The owner says a pending payment did not go through: it stays,
    /// struck through, and counts for nothing. Only a pending one: a
    /// confirmed payment is its wallet's word, and a failed one already is.
    /// Returns it failed, or nil when it was not pending or is gone.
    @discardableResult
    public func markFailed(_ id: UUID) -> Transaction? {
        guard let index = index(of: id), transactions[index].status == .pending else { return nil }
        transactions[index] = transactions[index].markedFailed()
        save()
        return transactions[index]
    }

    /// Confirm Without Message: the owner says it went through with no
    /// message to show, so its fee comes from `Tariff` for the wallet it
    /// was dialled with (`fallback` for one saved before that was kept).
    /// Returns it confirmed, or nil when it already was or is gone.
    @discardableResult
    public func confirmByHand(_ id: UUID, fallback: Recipient.Network) -> Transaction? {
        guard let index = index(of: id), transactions[index].status != .confirmed else { return nil }
        transactions[index] = transactions[index].confirmedByHand(wallet: fallback)
        save()
        return transactions[index]
    }

    /// A category the owner picked on the payment's page (nil for none):
    /// a category chosen by hand, which StarHash never changes after.
    public func chooseCategory(_ category: String?, for id: UUID) {
        guard let index = index(of: id) else { return }
        transactions[index].category = category
        transactions[index].categoryChosenByHand = true
        save()
    }

    // MARK: Categories StarHash works out

    /// Names by the rules (`TransactionCategorizer`) every payment that
    /// `awaitsCategory`, saved once for them all. Returns how many it named.
    @discardableResult
    public func categorizeByRules() -> Int {
        var count = 0
        for index in transactions.indices where transactions[index].awaitsCategory {
            guard let category = TransactionCategorizer.category(of: transactions[index]) else { continue }
            transactions[index].category = category.rawValue
            count += 1
        }
        if count > 0 { save() }
        return count
    }

    /// A category worked out elsewhere (the on-device model): it only fills
    /// a gap, so one named meanwhile, by hand above all, stays. Returns
    /// whether it was taken.
    @discardableResult
    public func fillCategory(_ category: TransactionCategory, for id: UUID) -> Bool {
        guard let index = index(of: id), transactions[index].awaitsCategory else { return false }
        transactions[index].category = category.rawValue
        save()
        return true
    }

    // MARK: Places

    /// Leave to write where a payment was made once its fix arrives: taken
    /// when locating starts. Nearby turned off or Delete All Data in
    /// between makes it stale, and a late fix is dropped.
    public struct PlaceTicket: Equatable, Sendable {
        fileprivate let generation: Int
    }

    public func placeTicket() -> PlaceTicket {
        PlaceTicket(generation: locationsGeneration)
    }

    /// Where a payment was made, from a fix that came after it was dialled
    /// (`Nearby.remembersPlace` decides whether it should be kept at all).
    /// Returns false when the ticket is stale or the payment is gone.
    @discardableResult
    public func attachPlace(_ place: Transaction.Coordinate, to id: UUID, ticket: PlaceTicket) -> Bool {
        guard ticket.generation == locationsGeneration, let index = index(of: id) else { return false }
        transactions[index].location = place
        save()
        return true
    }

    private func index(of id: UUID) -> Int? {
        transactions.firstIndex { $0.id == id }
    }

    /// Files the owner's own transfers afresh, as their numbers are first
    /// given or change: money to or from one of their numbers as
    /// `ownAccounts`, and money filed so whose number is no longer theirs
    /// back to what the rules make of it. A category chosen by hand stays,
    /// and so does a move the message itself calls their own (MoMo's
    /// virtual card), which has no number to stop being theirs. Returns
    /// how many it changed.
    @discardableResult
    public func refileOwnTransfers() -> Int {
        let own = TransactionCategory.ownAccounts.rawValue
        var count = 0
        for index in transactions.indices {
            let transaction = transactions[index]
            guard !transaction.categoryChosenByHand, transaction.counterparty.kind == .phone else { continue }
            let owned = ownCategory(for: transaction.counterparty) != nil
            if owned, transaction.category != own {
                transactions[index].category = own
            } else if !owned, transaction.category == own {
                transactions[index].category = TransactionCategorizer.category(of: transaction)?.rawValue
            } else {
                continue
            }
            count += 1
        }
        if count > 0 { sortAndSave() }
        return count
    }

    /// What `apply` did with a message.
    public enum Applied: Equatable, Sendable {
        /// It confirmed a payment StarHash dialled; `previous` is how that
        /// payment stood before (pending, or failed for want of a message).
        case confirmed(Transaction, previous: Transaction)
        /// It logged a movement StarHash did not dial.
        case added(Transaction)
        /// It had been applied before, to this transaction: nothing changed.
        case alreadyApplied(Transaction)

        /// The transaction it confirmed, added or found.
        public var transaction: Transaction {
            switch self {
            case .confirmed(let t, _), .added(let t), .alreadyApplied(let t): t
            }
        }
    }

    /// Applies a carrier SMS: confirms the matching pending payment (same
    /// amount and destination, dialled within 6 hours of the message; the
    /// closest one when there are several) or adds a new transaction. A
    /// message already applied changes nothing.
    @discardableResult
    public func apply(_ sms: ParsedSMS, receivedAt now: Date = .now) -> Applied {
        if !hasReadFile { sealedMessages.append((.transaction(sms), now)) }
        if let existing = alreadyApplied(sms) { return .alreadyApplied(existing) }
        let date = sms.date ?? now
        if sms.direction == .outgoing, let index = pendingMatch(for: sms, at: date) {
            let previous = transactions[index]
            return .confirmed(confirm(at: index, with: sms), previous: previous)
        }
        let transaction = Transaction(
            direction: sms.direction, counterparty: sms.counterparty, amount: sms.amount,
            fee: sms.fee, date: date, status: .confirmed, source: .sms,
            reference: sms.reference, balanceAfter: sms.balanceAfter, category: ownCategory(for: sms.counterparty) ?? sms.category,
            wallet: sms.wallet, messageDate: sms.date
        )
        if !hasReadFile { sealedAdditions.insert(transaction.id) }
        add(transaction)
        return .added(transaction)
    }

    /// Confirms the payment at `index` with the message that says it went
    /// through, and returns it.
    private func confirm(at index: Int, with sms: ParsedSMS) -> Transaction {
        var match = transactions[index]
        match.status = .confirmed
        // A failed payment had a message after all.
        match.failureReason = nil
        // The fee only ever comes from the SMS, with MoMoAdvance's on
        // top when its message came first.
        match.fee = match.fee(adding: sms.fee)
        match.reference = sms.reference
        match.balanceAfter = sms.balanceAfter
        match.messageDate = sms.date
        match.wallet = sms.wallet
        // A category chosen by hand stays; one the message gives fills a gap.
        if match.category == nil { match.category = ownCategory(for: match.counterparty) ?? sms.category }
        // A merchant takes the name its code is registered under, from
        // a message that names the code: it can differ from the shop's
        // sign, and it is what the code shows as from now on (Activity,
        // Recent, Nearby). A message without the code may be another
        // payment's of the same amount, so it only fills a missing
        // name. A person keeps the name they were paid under.
        if match.counterparty.kind == .merchant, !sms.counterparty.destination.isEmpty,
           let name = sms.counterparty.name {
            match.counterparty.name = name
        } else if match.counterparty.name == nil {
            match.counterparty.name = sms.counterparty.name
        }
        transactions[index] = match
        sortAndSave()
        return match
    }

    /// Applies a message saying a payment did not go through: the payment
    /// it matches, as `apply` matches one, is marked failed (with the reason
    /// `.message`). One that matches nothing is ignored: StarHash keeps no
    /// record of attempts it did not dial. Returns the payment it failed.
    @discardableResult
    public func applyFailure(_ sms: ParsedSMS, receivedAt now: Date = .now) -> Transaction? {
        if !hasReadFile { sealedMessages.append((.failure(sms), now)) }
        guard sms.direction == .outgoing, !sms.counterparty.destination.isEmpty,
              let index = pendingMatch(for: sms, at: sms.date ?? now) else { return nil }
        var failed = transactions[index].markedFailed()
        failed.failureReason = .message
        transactions[index] = failed
        save()
        return failed
    }

    /// Applies a MoMoAdvance message: the overdraft's access fee joins the
    /// fee of the payment it paid for. That is the outgoing payment whose
    /// own message, already applied, gives the same moment to the second,
    /// or else the closest one from StarHash still waiting for its message
    /// (it takes the access fee now and its own fee when that arrives). A
    /// message applied twice changes nothing; one that matches no payment
    /// is ignored. Returns the payment it added the fee to.
    @discardableResult
    public func applyOverdraft(_ use: OverdraftUse, receivedAt now: Date = .now) -> Transaction? {
        if !hasReadFile { sealedMessages.append((.overdraft(use), now)) }
        guard use.accessFee > 0, let index = overdraftMatch(for: use, at: use.date ?? now) else { return nil }
        return addAccessFee(of: use, at: index)
    }

    /// The access fee joins the payment at `index`: in its fee at once when
    /// it is confirmed, or when its own message confirms it.
    private func addAccessFee(of use: OverdraftUse, at index: Int) -> Transaction {
        var paid = transactions[index]
        guard paid.accessFee != use.accessFee else { return paid }
        if paid.status == .confirmed {
            paid.fee = (paid.walletFee ?? 0) + use.accessFee
        }
        paid.accessFee = use.accessFee
        transactions[index] = paid
        save()
        return paid
    }

    // MARK: Verify

    /// Checks a payment against a wallet message its owner pasted (iOS lets
    /// no app read Messages, so Verify reads the one they copy) and
    /// applies it, only when it is this payment's: the same amount, the
    /// same number or code (or the same kind of payment when the message
    /// leaves it out), the same wallet, and within six hours of when it
    /// was dialled. A message the automation logged on its own, unable to
    /// match it, joins the payment instead of standing beside it. Nil when
    /// the payment is gone.
    @discardableResult
    public func verify(_ id: UUID, withMessage text: String) -> Verification? {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return nil }
        let payment = transactions[index]
        switch CarrierSMS.read(text) {
        case .transaction(let sms):
            guard settles(payment, with: sms, at: sms.date) else {
                return .anotherPayment(amount: sms.amount, counterparty: sms.counterparty)
            }
            if let other = alreadyApplied(sms), other.id != id {
                guard other.source == .sms else { return .confirmedAnother(other) }
                transactions.removeAll { $0.id == other.id }
            }
            guard let index = transactions.firstIndex(where: { $0.id == id }) else { return nil }
            return .confirmed(confirm(at: index, with: sms))
        case .failure(let failure):
            guard settles(payment, with: failure, at: failure.date) else {
                return .anotherPayment(amount: failure.amount, counterparty: failure.counterparty)
            }
            var failed = payment.markedFailed()
            failed.failureReason = .message
            transactions[index] = failed
            save()
            return .failed(failed)
        case .overdraft(let use):
            guard use.accessFee > 0, overdraftCovers(payment, use, at: use.date ?? payment.date) else {
                return .anotherPayment(amount: use.amount, counterparty: nil)
            }
            return .overdraft(addAccessFee(of: use, at: index))
        case nil:
            return .notAMessage
        }
    }

    /// Marks failed every payment dialled from StarHash since `since` that
    /// is still pending `window` after it was dialled (`AutoVerify`): with
    /// auto-verify on, its message would have come by then. Only the app
    /// calls this, and only while auto-verify is on and working; payments
    /// from before it was set up are left as they are. Returns those it
    /// failed.
    @discardableResult
    public func expireUnconfirmed(
        dialledSince since: Date,
        now: Date = .now,
        window: TimeInterval = AutoVerify.confirmationWindow
    ) -> [Transaction] {
        var expired: [Transaction] = []
        for index in transactions.indices {
            let t = transactions[index]
            guard t.failsUnconfirmed(dialledSince: since), now.timeIntervalSince(t.date) >= window else { continue }
            var failed = t.markedFailed()
            failed.failureReason = .noMessage
            transactions[index] = failed
            expired.append(failed)
        }
        if !expired.isEmpty { save() }
        return expired
    }

    /// The transaction a message was already applied to: the same carrier
    /// reference, or, for a message without one, the same movement at the
    /// same moment. The automation can run twice for one SMS, and the
    /// Process Carrier SMS action can be run by hand.
    private func alreadyApplied(_ sms: ParsedSMS) -> Transaction? {
        if let reference = sms.reference {
            return transactions.first { $0.reference == reference }
        }
        guard let date = sms.date else { return nil }
        return transactions.first {
            $0.messageDate == date && $0.direction == sms.direction && $0.amount == sms.amount
                && $0.counterparty.destination == sms.counterparty.destination
        }
    }

    /// The pending payment a sent-money message confirms, or fails. A
    /// message that leaves the number or code out (a merchant's name alone,
    /// a transfer to the other network) settles for the same kind of
    /// payment. A payment dialled with the other wallet is never the one.
    /// One failed for want of a message counts as pending here, so a late
    /// message still settles it.
    private func pendingMatch(for sms: ParsedSMS, at date: Date) -> Int? {
        transactions.indices
            .filter {
                let t = transactions[$0]
                let open = t.status == .pending || (t.status == .failed && t.failureReason == .noMessage)
                return open && settles(t, with: sms, at: date)
            }
            .min { abs(transactions[$0].date.timeIntervalSince(date)) < abs(transactions[$1].date.timeIntervalSince(date)) }
    }

    /// How far apart a payment and its message can be.
    private static let matchWindow: TimeInterval = 6 * 3600

    /// Whether a sent-money message is about `payment`: the same amount,
    /// wallet and number or code, within `matchWindow` of `date` (when the
    /// message gives one).
    private func settles(_ payment: Transaction, with sms: ParsedSMS, at date: Date?) -> Bool {
        let destination = sms.counterparty.destination
        let sameDestination = destination.isEmpty
            ? payment.counterparty.kind == sms.counterparty.kind
            : payment.counterparty.destination == destination
        return sms.direction == .outgoing && payment.direction == .outgoing && payment.amount == sms.amount
            && (payment.wallet == nil || payment.wallet == sms.wallet)
            && sameDestination && abs(payment.date.timeIntervalSince(date ?? payment.date)) < Self.matchWindow
    }

    /// The payment an overdraft paid for. It covered at most the payment
    /// and its fee (less when the balance paid the rest), which rules out
    /// a smaller payment made about the same time. Only MTN lends.
    private func overdraftMatch(for use: OverdraftUse, at date: Date) -> Int? {
        let mtn = { (t: Transaction) in t.direction == .outgoing && (t.wallet == nil || t.wallet == .mtn) }
        if let messageDate = use.date, let index = transactions.firstIndex(where: {
            mtn($0) && $0.status == .confirmed && $0.messageDate == messageDate
                && use.amount <= $0.amount + ($0.walletFee ?? 0)
        }) {
            return index
        }
        return transactions.indices
            .filter {
                let t = transactions[$0]
                let open = t.status == .pending || (t.status == .failed && t.failureReason == .noMessage)
                return open && t.source == .app && t.messageDate == nil && overdraftCovers(t, use, at: date)
            }
            .min { abs(transactions[$0].date.timeIntervalSince(date)) < abs(transactions[$1].date.timeIntervalSince(date)) }
    }

    /// Whether MoMoAdvance could have paid for `payment`: an MTN payment
    /// within `matchWindow` of `date`, costing at least what it lent.
    private func overdraftCovers(_ payment: Transaction, _ use: OverdraftUse, at date: Date) -> Bool {
        let fee = payment.walletFee ?? Tariff.fee(sending: payment.amount, to: payment.counterparty, from: .mtn) ?? 0
        return payment.direction == .outgoing && (payment.wallet == nil || payment.wallet == .mtn)
            && use.amount <= payment.amount + fee
            && abs(payment.date.timeIntervalSince(date)) < Self.matchWindow
    }

    // MARK: Disk

    /// Reads the file again (the app calls this on returning to the
    /// foreground), unless it is known to hold just what is in memory, as
    /// at launch, just after it was read. A file that cannot be decoded is
    /// moved aside rather than overwritten, so it can still be recovered.
    public func reloadFromDisk() {
        guard let file else { return }
        if hasReadFile, !file.mayHaveChanged() { return }
        switch file.read() {
        case .missing:
            settleSealed()
        case .sealed:
            hasReadFile = false
        case .damaged:
            file.setAside()
            settleSealed()
        case .read(let saved):
            if hasReadFile {
                transactions = saved.sorted { $0.date > $1.date }
            } else {
                // What changed while the file was sealed is newer than the
                // file, so it wins; everything else comes from the file. The
                // messages that came meanwhile are applied again over it all.
                let kept = transactions.filter { !sealedAdditions.contains($0.id) }
                let inMemory = Set(kept.map(\.id))
                transactions = (kept + saved.filter { !inMemory.contains($0.id) })
                    .sorted { $0.date > $1.date }
                let queued = sealedMessages
                settleSealed()
                for (message, receivedAt) in queued {
                    switch message {
                    case .transaction(let sms): apply(sms, receivedAt: receivedAt)
                    case .failure(let sms): applyFailure(sms, receivedAt: receivedAt)
                    case .overdraft(let use): applyOverdraft(use, receivedAt: receivedAt)
                    }
                }
                file.write(transactions)
            }
        }
    }

    /// The file reads, or there is none to read: what is in memory is all
    /// there is, and nothing is waiting to be applied again.
    private func settleSealed() {
        hasReadFile = true
        sealedMessages = []
        sealedAdditions = []
    }

    private func sortAndSave() {
        transactions.sort { $0.date > $1.date }
        save()
    }

    private func save() {
        guard let file else { return }
        if !hasReadFile {
            // Merges and writes once the file reads; until then, memory only.
            reloadFromDisk()
            return
        }
        file.write(transactions)
    }
}
