import Foundation

/// The shape of the little tree on the owner's QR code, read straight off
/// what the code holds.
///
/// The number is its branches: one to a digit, clockwise from the top, each
/// as long as its digit, 0 the shortest and 9 the longest. The name is its
/// growth: every letter makes the whole tree wider and taller. So it has a
/// branch more with each digit typed, no two numbers have the same tree, and
/// the same number and name always have the same one, on any iPhone.
public struct OwnerTree: Hashable, Sendable {
    /// How far each branch reaches, of the code's width. One whose digit is
    /// still to come is a bud.
    public let branches: [Double]
    /// Of the code's width: how far the crown does up and down, and how tall
    /// the trunk is.
    public let height: Double
    public let trunk: Double

    /// No crown reaches further, so none covers the code's corner squares.
    public static let furthest = 0.41

    /// A Rwandan number's digits.
    private static let count = 10

    public init(number: String, name: String) {
        // The first letters show the most, and none ever counts for nothing.
        let letters = name.count { !$0.isWhitespace }
        let growth = 1 - pow(0.88, Double(letters))
        let size = 0.25 + 0.085 * growth
        let digits = number.compactMap { $0.isASCII ? $0.wholeNumberValue : nil }
        branches = (0..<Self.count).map { place in
            guard digits.indices.contains(place) else { return size * 0.4 }
            return size * (0.72 + 0.46 * Double(digits[place]) / 9)
        }
        height = 0.19 + 0.13 * growth
        trunk = 0.13 + 0.11 * growth
    }

    /// How far the crown reaches towards `angle`, of the code's width:
    /// clockwise from the right, seen from above. Between two branches the
    /// edge runs smoothly from one to the other.
    public func reach(towards angle: Double) -> Double {
        let turns = (angle / (2 * .pi) + 0.25).truncatingRemainder(dividingBy: 1)
        let place = (turns < 0 ? turns + 1 : turns) * Double(branches.count)
        let before = Int(place) % branches.count, after = (before + 1) % branches.count
        let along = (1 - cos((place - place.rounded(.down)) * .pi)) / 2
        return branches[before] + (branches[after] - branches[before]) * along
    }
}
