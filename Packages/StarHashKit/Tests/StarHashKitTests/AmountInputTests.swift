import StarHashKit
import Testing

struct AmountInputTests {
    private func typed(_ keys: [AmountInput.Key], maximum: Int = Money.maximumAmount) -> AmountInput {
        var input = AmountInput(maximum: maximum)
        for key in keys { input.apply(key) }
        return input
    }

    @Test func digitsAppend() {
        #expect(typed([.digit(5), .digit(0), .digit(0), .digit(0)]).value == 5_000)
    }

    @Test func leadingZerosAreIgnored() {
        var input = AmountInput()
        #expect(input.apply(.digit(0)) == false)
        #expect(input.value == 0)
        input.apply(.digit(7))
        #expect(input.value == 7)
    }

    @Test func deleteDropsTheLastDigit() {
        #expect(typed([.digit(1), .digit(2), .digit(3), .delete]).value == 12)
        var empty = AmountInput()
        #expect(empty.apply(.delete) == false)
    }

    @Test func clearResets() {
        let input = typed([.digit(9), .digit(9), .clear])
        #expect(input.value == 0)
        #expect(input.isZero)
    }

    @Test func digitsPastTheCeilingAreRefused() {
        var input = AmountInput(value: 1_000_000)
        #expect(input.apply(.digit(0)) == true)
        #expect(input.value == 10_000_000)
        #expect(input.apply(.digit(0)) == false)
        #expect(input.value == 10_000_000)

        var near = AmountInput(value: 1_000_001)
        #expect(near.apply(.digit(0)) == false)
        #expect(near.value == 1_000_001)
    }

    @Test func initialValueIsClamped() {
        #expect(AmountInput(value: -4).value == 0)
        #expect(AmountInput(value: 12_000_000).value == Money.maximumAmount)
        #expect(Money.maximumAmount == 10_000_000)
    }

    @Test func invalidDigitIsIgnored() {
        var input = AmountInput()
        #expect(input.apply(.digit(12)) == false)
    }

    @Test func hugeCeilingDoesNotOverflow() {
        var input = AmountInput(value: Int.max / 10, maximum: .max)
        #expect(input.apply(.digit(9)) == false)
        #expect(input.apply(.digit(7)) == true)
        #expect(input.value == .max)
    }

    @Test(arguments: [
        ("5000", 5_000), ("5,000", 5_000), ("RWF 5,000", 5_000), ("5 000 Frw", 5_000),
        ("5,000.00", 5_000), ("5.000", 5_000), ("1'250'000", 1_250_000), ("  35000\n", 35_000),
        ("5\u{202F}000", 5_000), ("Frw5000", 5_000), ("12,50", 12),
    ])
    func pastedAmounts(text: String, value: Int) {
        #expect(AmountInput(pasted: text)?.value == value)
    }

    @Test(arguments: ["", "abc", "0", "0.00", "-500", "5,000 for lunch", "0788123456", "99999999999999999999", "Pay 5k"])
    func pastedNonAmounts(text: String) {
        #expect(AmountInput(pasted: text) == nil)
    }

    @Test func pastedAmountOverTheCeilingIsTurnedAway() {
        #expect(AmountInput(pasted: "1,001", maximum: 1_000) == nil)
        #expect(AmountInput(pasted: "1,000", maximum: 1_000)?.value == 1_000)
    }
}
