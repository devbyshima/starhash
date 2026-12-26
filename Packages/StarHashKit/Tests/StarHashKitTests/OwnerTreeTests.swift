import Foundation
import Testing
@testable import StarHashKit

@Suite struct OwnerTreeTests {
    private static let angles = stride(from: 0, to: 2 * Double.pi, by: 0.05)

    private static var someone: [(number: String, name: String)] {
        var generator = Steady()
        let names = ["", "Ariane", "Eric", "Mama", "Jean Claude", "Uwase Diane", "Kantine ya Remera", "Ngabo"]
        return (0..<400).map { index in
            let digits = (0..<7).map { _ in String(Int.random(in: 0...9, using: &generator)) }.joined()
            return (["078", "079", "072", "073"][index % 4] + digits, names[index % names.count])
        }
    }

    /// The same numbers every run.
    private struct Steady: RandomNumberGenerator {
        var state: UInt64 = 7
        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state ^ (state >> 29)
        }
    }

    /// Kept as it is, so nobody's tree changes with an update.
    @Test func aTreeStaysTheSame() {
        let tree = OwnerTree(number: "0788123456", name: "Ariane")
        #expect(tree == OwnerTree(number: "0788123456", name: "Ariane"))
        #expect(abs(tree.branches[0] - 0.21277) < 0.0001)
        #expect(abs(tree.branches[2] - 0.33360) < 0.0001)
        #expect(abs(tree.height - 0.25963) < 0.0001)
        #expect(abs(tree.trunk - 0.18892) < 0.0001)
    }

    /// The number can be read off it: clockwise from the top, a branch to a
    /// digit, as long as the digit.
    @Test func eachDigitIsABranch() {
        for (number, name) in Self.someone {
            let tree = OwnerTree(number: number, name: name)
            let shortest = OwnerTree(number: "0", name: name).branches[0]
            let longest = OwnerTree(number: "9", name: name).branches[0]
            let read = (0..<10).map { place in
                let reach = tree.reach(towards: (Double(place) / 10 - 0.25) * 2 * .pi)
                return String(Int(((reach - shortest) / (longest - shortest) * 9).rounded()))
            }
            #expect(read.joined() == number)
        }
    }

    /// Typed, a digit grows its own branch from a bud, and moves no other.
    @Test func aDigitGrowsItsBranch() {
        for (number, name) in Self.someone {
            for count in 1...10 {
                let before = OwnerTree(number: String(number.prefix(count - 1)), name: name).branches
                let after = OwnerTree(number: String(number.prefix(count)), name: name).branches
                #expect(after[count - 1] > before[count - 1])
                #expect(before.indices.allSatisfy { $0 == count - 1 || before[$0] == after[$0] })
            }
        }
    }

    /// A longer name is a bigger tree, by every letter of it.
    @Test func eachLetterGrowsIt() {
        let name = "Jean Claude Niyonzima"
        for count in 1...name.count where !name.prefix(count).hasSuffix(" ") {
            let before = OwnerTree(number: "0788123456", name: String(name.prefix(count - 1)))
            let after = OwnerTree(number: "0788123456", name: String(name.prefix(count)))
            #expect(zip(before.branches, after.branches).allSatisfy { $0 < $1 })
            #expect(after.height > before.height && after.trunk > before.trunk)
        }
        #expect(OwnerTree(number: "0788123456", name: "Jean Claude") == OwnerTree(number: "0788123456", name: "JeanClaude"))
    }

    /// Nobody else has one like it.
    @Test func everyNumberHasItsOwn() {
        let trees = Self.someone.map { OwnerTree(number: $0.number, name: "Ariane") }
        #expect(Set(trees).count == Set(Self.someone.map(\.number)).count)
    }

    /// None covers a corner square, or is too small to see.
    @Test func everyTreeFitsTheCode() {
        let longest = String(repeating: "Niyonzima", count: 6)
        for (number, name) in Self.someone + [("0799999999", longest), ("0700000000", "")] {
            let tree = OwnerTree(number: number, name: name)
            for angle in Self.angles {
                let reach = tree.reach(towards: angle)
                #expect(reach >= 0.149 && reach <= OwnerTree.furthest)
            }
            #expect(tree.trunk >= 0.12 && tree.trunk <= 0.26)
        }
    }
}
