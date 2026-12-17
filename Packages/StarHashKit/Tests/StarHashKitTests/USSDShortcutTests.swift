import Foundation
import Testing
@testable import StarHashKit

@MainActor
struct USSDShortcutTests {
    private func freshDefaults() -> UserDefaults {
        TestDefaults("USSDShortcutTests")
    }

    @Test func startsWithTheDefaults() {
        let list = USSDShortcutList(defaults: freshDefaults())
        #expect(list.shortcuts.map(\.code) == ["*182*7*1#", "*182*7*2#", "*182*3*8#", "*182*2*6#", "*581#", "*562#"])
    }

    @Test func aListSavedWithTheFourDefaultsGetsTheTwoNewOnesOnce() throws {
        let defaults = freshDefaults()
        // A list saved by 1.x, which came with four codes, with Airport
        // parking deleted by its owner.
        let four = Array(USSDShortcut.defaults.prefix(4))
        defaults.set(try JSONEncoder().encode(four.filter { $0.code != "*182*3*8#" }), forKey: "buyShortcuts")
        defaults.set(four.map(\.id.uuidString), forKey: "buyShortcuts.seenDefaults")
        let list = USSDShortcutList(defaults: defaults)
        #expect(list.shortcuts.map(\.code) == ["*182*7*1#", "*182*7*2#", "*182*2*6#", "*581#", "*562#"])
        // Deleted, a new one stays deleted.
        list.remove(USSDShortcut.defaults[5].id)
        #expect(USSDShortcutList(defaults: defaults).shortcuts.map(\.code) == ["*182*7*1#", "*182*7*2#", "*182*2*6#", "*581#"])
    }

    @Test func aListSavedBeforeGetsNewDefaultsOnceAndKeepsDeletions() throws {
        let defaults = freshDefaults()
        // A list saved before the Virtual Card was a default, when Gwamon'
        // Pack still was one, with Cash out deleted by its owner.
        let gwamon = USSDShortcut(id: UUID(uuidString: "5E2A7C1E-0003-4000-8000-000000000003")!, name: "Gwamon' Pack", code: "*154*0#")
        let old = [USSDShortcut.defaults[0], gwamon, USSDShortcut.defaults[2]]
        defaults.set(try JSONEncoder().encode(old), forKey: "buyShortcuts")
        let list = USSDShortcutList(defaults: defaults)
        // Gwamon' Pack, no longer a default, stays where it was kept.
        #expect(list.shortcuts.map(\.code) == ["*182*7*1#", "*154*0#", "*182*3*8#", "*182*2*6#", "*581#", "*562#"])
        // Deleted again, it stays deleted.
        list.remove(USSDShortcut.defaults[3].id)
        #expect(!USSDShortcutList(defaults: defaults).shortcuts.map(\.code).contains("*182*2*6#"))
    }

    @Test func pinsAndRemembers() {
        let defaults = freshDefaults()
        let list = USSDShortcutList(defaults: defaults)
        #expect(list.pinned.isEmpty)
        let parking = USSDShortcut.defaults[2].id
        list.setPinned(parking, true)
        #expect(list.pinned.map(\.id) == [parking])
        #expect(list.unpinned.count == 5)
        #expect(USSDShortcutList(defaults: defaults).pinned.map(\.id) == [parking])
        list.setPinned(parking, false)
        #expect(list.pinned.isEmpty)
    }

    @Test func pinsEightAtMost() throws {
        let list = USSDShortcutList(defaults: freshDefaults())
        for index in 0..<6 { list.add(name: "Code \(index)", code: "*\(100 + index)#") }
        let ids = list.shortcuts.map(\.id)
        try #require(ids.count == 12)
        for id in ids.prefix(8) { #expect(list.setPinned(id, true)) }
        #expect(!list.canPin)
        #expect(!list.setPinned(ids[8], true))
        #expect(list.pinned.count == 8)
        #expect(list.setPinned(ids[0], false))
        #expect(list.setPinned(ids[8], true))
    }

    @Test func reordersPinnedAndRemembers() throws {
        let defaults = freshDefaults()
        let list = USSDShortcutList(defaults: defaults)
        let ids = list.shortcuts.map(\.id)
        try #require(ids.count == 6)
        for id in ids.prefix(4) { list.setPinned(id, true) }

        list.movePinned(ids[0], to: ids[2])
        #expect(list.pinned.map(\.id) == [ids[1], ids[2], ids[0], ids[3]])
        list.movePinned(ids[3], to: ids[1])
        #expect(list.pinned.map(\.id) == [ids[3], ids[1], ids[2], ids[0]])
        #expect(USSDShortcutList(defaults: defaults).pinned.map(\.id) == [ids[3], ids[1], ids[2], ids[0]])

        // An unpinned code is not moved among the pinned.
        list.setPinned(ids[2], false)
        list.movePinned(ids[2], to: ids[3])
        #expect(list.pinned.map(\.id) == [ids[3], ids[1], ids[0]])
    }

    @Test func readsAListSavedBeforePinning() throws {
        let defaults = freshDefaults()
        let old = #"[{"id":"5E2A7C1E-0003-4000-8000-000000000003","name":"Gwamon","code":"*154*0#"}]"#
        defaults.set(Data(old.utf8), forKey: "buyShortcuts")
        let list = USSDShortcutList(defaults: defaults)
        // The defaults added since join it.
        #expect(list.shortcuts.map(\.code) == ["*154*0#", "*182*2*6#", "*581#", "*562#"])
        #expect(list.shortcuts.first?.isPinned == false)
    }

    @Test func acceptsOnlyRealCodes() {
        #expect(USSDShortcut.code(from: " *182 *7*1# ") == "*182*7*1#")
        #expect(USSDShortcut.code(from: "#100#") == "#100#")
        #expect(USSDShortcut.code(from: "182#") == nil)
        #expect(USSDShortcut.code(from: "*182*7") == nil)
        #expect(USSDShortcut.code(from: "*abc#") == nil)
        #expect(USSDShortcut.code(from: "*#") == nil)
        #expect(USSDShortcut.code(from: "*1٢3#") == nil)
    }

    @Test func addsEditsAndRemovesAndRemembers() throws {
        let defaults = freshDefaults()
        let list = USSDShortcutList(defaults: defaults)
        #expect(list.add(name: "  Airtime ", code: "*182*2*1#"))
        #expect(!list.add(name: "", code: "*182*2*1#"))
        #expect(!list.add(name: "Nope", code: "182"))
        let added = try #require(list.shortcuts.last)
        #expect(added.name == "Airtime")

        #expect(added.detail == nil && added.symbol == nil)

        #expect(list.update(added.id, name: "Top up", code: "*182*2*1*1#", detail: "  For my number ", symbol: "phone.fill"))
        list.remove(USSDShortcut.defaults[0].id)

        let reloaded = USSDShortcutList(defaults: defaults)
        #expect(reloaded.shortcuts.count == USSDShortcut.defaults.count)
        #expect(reloaded.shortcuts.last?.name == "Top up")
        #expect(reloaded.shortcuts.last?.code == "*182*2*1*1#")
        #expect(reloaded.shortcuts.last?.detail == "For my number")
        #expect(reloaded.shortcuts.last?.symbol == "phone.fill")
        #expect(!reloaded.shortcuts.contains { $0.id == USSDShortcut.defaults[0].id })

        reloaded.reset()
        #expect(reloaded.shortcuts == USSDShortcut.defaults)
        #expect(USSDShortcutList(defaults: defaults).shortcuts == USSDShortcut.defaults)
    }
}
