import StarHashKit
import SwiftUI

// MARK: - The menus, and what they come to

/// The iPhone's keypad with the menus over it, and then the payment as its
/// owner would say it, how much and to whom, over the one code StarHash
/// dials for it, which all the answers go into.
struct StoryMenusScene: View {
    let isExplained: Bool
    /// Whether the splash's mark has become the star of *182#.
    let isStarHere: Bool
    /// Whether the amount has left, on its way to Pay.
    let isAmountGone: Bool
    let scene: Namespace.ID
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let answers = StoryMenus.answers

    @State private var hasCalled = false
    /// How much of 182# has followed the star, and the key it is on.
    @State private var dialled = 0
    @State private var pressed: String?
    /// How many menus have come, how much of the last is answered, and
    /// whether its Reply is down.
    @State private var menus = 0
    @State private var typed = 0
    @State private var replies = false
    /// How many answers are in the code.
    @State private var folded = 0
    @State private var isNarrow = false
    /// The line down to the code, and the mark that dials it.
    @State private var showsLine = false
    @State private var showsMark = false

    var body: some View {
        ZStack {
            if !isExplained {
                GeometryReader { stage in
                    ZStack(alignment: .top) {
                        PhoneKeypad(
                            dialled: dialled, isStarHere: isStarHere, pressed: pressed,
                            hasCalled: hasCalled, isCovered: menus > 0, scene: scene
                        ) { hasCalled = true }
                        pile
                    }
                    .frame(width: PhoneKeypad.size.width, height: PhoneKeypad.size.height, alignment: .top)
                    // All of it smaller on a small iPhone.
                    .scaleEffect(min(1, stage.size.height / PhoneKeypad.size.height))
                    .frame(width: stage.size.width, height: stage.size.height)
                }
                .transition(.menusLeave)
            }
            reason
        }
        .accessibilityHidden(!isExplained)
        .task { try? await play() }
        .task(id: hasCalled) { if hasCalled { try? await answer() } }
        .onChange(of: isExplained) { _, isExplained in
            if isExplained { Task { try? await fold() } }
        }
        .onAppear {
            // Its end state: the menus answered, or folded away already.
            if reduceMotion, !isExplained {
                dialled = PhoneStar.rest.count
                menus = answers.count
                typed = answers[menus - 1].count
            }
            if isExplained {
                folded = answers.count
                showsLine = true
                showsMark = true
            }
        }
    }

    // MARK: The menus

    /// One over the other under *182#, each a little lower, so what the
    /// ones before asked, and were answered, can still be read.
    private var pile: some View {
        ZStack(alignment: .top) {
            ForEach(0..<menus, id: \.self) { index in
                let depth = CGFloat(menus - 1 - index)
                PhoneMenu(
                    index: index,
                    answer: index == menus - 1 ? String(answers[index].prefix(typed)) : answers[index],
                    isAnswered: depth > 0,
                    isReplying: replies && depth == 0,
                    scene: scene
                )
                .scaleEffect(1 - 0.045 * depth, anchor: .top)
                .offset(y: Self.step * CGFloat(index))
                .transition(.offset(y: 40).combined(with: .scale(scale: 0.92)).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.top, 58)
    }

    /// How far each menu is under the one before.
    private static let step: CGFloat = 55

    // MARK: The reason

    private var reason: some View {
        VStack(spacing: 0) {
            // Its place is kept, so nothing moves as it comes.
            said.hidden().overlay {
                if isExplained { said.transition(reduceMotion ? .opacity : .onboardingChange) }
            }
            // From what is said to what is dialled.
            Capsule()
                .fill(Color.starhashSecondaryText.opacity(0.3))
                .frame(width: 3, height: 44)
                .scaleEffect(y: showsLine || reduceMotion ? 1 : 0, anchor: .top)
                .opacity(showsLine ? 1 : 0)
                .padding(.vertical, 22)
            dials
        }
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .combine)
        // The whole stage, so what leaves it stays where it was.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// "5,000 RWF to Mama."
    private var said: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Money.format(OnboardingSample.amount))
                    .font(.starhashFixed(StoryPart.saidSize, weight: .bold))
                    .foregroundStyle(Color.starhashPrimaryText)
                    .opacity(isAmountGone ? 0 : 1)
                    .matchedGeometryEffect(id: StoryPart.said, in: scene, properties: .position, isSource: isExplained)
                Text(Money.currency)
                    .font(.starhashFixed(24, weight: .semibold))
                    .foregroundStyle(Color.starhashSecondaryText)
            }
            HStack(spacing: 10) {
                Text("to").foregroundStyle(Color.starhashSecondaryText)
                RecipientTile(tile: .for(OnboardingSample.mama, photoContactID: nil), size: 40)
                    .accessibilityHidden(true)
                Text(verbatim: OnboardingSample.mama.shownName).foregroundStyle(Color.starhashPrimaryText)
            }
            .font(.starhashFixed(28, weight: .semibold))
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// What StarHash makes of it.
    private var dials: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                StarHashMark(size: 20)
                    .scaleEffect(showsMark || reduceMotion ? 1 : 0.2)
                    .rotationEffect(.degrees(showsMark || reduceMotion ? 0 : -120))
                Text("StarHash dials")
                    .font(.starhashFixed(15, weight: .medium))
                    .foregroundStyle(Color.starhashSecondaryText)
            }
            .opacity(showsMark ? 1 : 0)
            StoryCode(count: folded, size: isNarrow ? 18 : 20, scene: scene)
                .matchedGeometryEffect(id: StoryPart.code, in: scene, properties: .position, isSource: isExplained)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .onboardingGlassCard()
        // The code clears the card's sides on the narrowest iPhone too.
        .onGeometryChange(for: Bool.self) { $0.size.width < 350 } action: { isNarrow = $0 }
        .opacity(isExplained ? 1 : 0)
    }

    // MARK: Playing

    /// The star lands and the rest is dialled after it. Then Call presses
    /// itself, if no one has.
    private func play() async throws {
        guard !reduceMotion, !isExplained else { return }
        let haptics = OnboardingHaptics.shared
        try await onboardingPause(StoryTiming.star)
        haptics.land(0.7)
        try await press("*")
        for (index, key) in PhoneStar.rest.enumerated() {
            guard !hasCalled else { return }
            dialled = index + 1
            haptics.key(0.7)
            try await press(String(key))
        }
        try await onboardingPause(1)
        guard !isExplained else { return }
        hasCalled = true
    }

    /// A key going down and up under what is dialled.
    private func press(_ key: String) async throws {
        withAnimation(.easeOut(duration: 0.05)) { pressed = key }
        try await onboardingPause(0.1)
        withAnimation(.easeOut(duration: 0.18)) { pressed = nil }
        try await onboardingPause(0.06)
    }

    /// The menus come and are answered, quicker as they go on.
    private func answer() async throws {
        let haptics = OnboardingHaptics.shared
        // Called before it was all there.
        dialled = PhoneStar.rest.count
        haptics.land(0.7)
        try await onboardingPause(0.45)
        for (index, answer) in answers.enumerated() {
            typed = 0
            withAnimation(.spring(duration: 0.42, bounce: 0.14)) { menus = index + 1 }
            haptics.land(0.55 + 0.1 * CGFloat(index))
            // The first is long, and is what makes the point.
            try await onboardingPause([1.0, 0.55, 0.42, 0.42][index])
            for count in 1...answer.count {
                typed = count
                haptics.key(answer.count == 1 ? 0.8 : 0.45)
                try await onboardingPause(answer.count > 6 ? 0.035 : 0.07)
            }
            try await onboardingPause([0.22, 0.18, 0.14, 0.2][index])
            withAnimation(.easeOut(duration: 0.1)) { replies = true }
            haptics.key(0.6)
            try await onboardingPause(0.16)
            withAnimation(.easeOut(duration: 0.12)) { replies = false }
        }
        try await onboardingPause(0.3)
        guard !isExplained else { return }
        onDone()
    }

    /// Every answer goes into the code, in the order it is dialled, the line
    /// comes down to it from what was said, and the mark lands over it.
    private func fold() async throws {
        guard !reduceMotion else {
            folded = answers.count
            return withAnimation(.easeInOut(duration: 0.25)) { (showsLine, showsMark) = (true, true) }
        }
        let haptics = OnboardingHaptics.shared
        for (index, gap) in [0.09, 0.08, 0.07, 0.16].enumerated() {
            withAnimation(.spring(duration: 0.55, bounce: 0.14)) { folded = index + 1 }
            haptics.key(0.7 + 0.1 * CGFloat(index))
            try await onboardingPause(gap)
        }
        withAnimation(.timingCurve(0.3, 0, 0.2, 1, duration: 0.34)) { showsLine = true }
        try await onboardingPause(0.22)
        withAnimation(.spring(duration: 0.55, bounce: 0.32)) { showsMark = true }
        haptics.land(1)
    }
}

private extension AnyTransition {
    /// The iPhone's own screens falling back as their answers leave them.
    static var menusLeave: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 24)),
            removal: .opacity.combined(with: .scale(scale: 0.92)).animation(.easeOut(duration: 0.2))
        )
    }
}

enum StoryTiming {
    /// The mark's way from the splash to the keypad.
    static let star = 0.62
}

// MARK: - The iPhone's keypad

/// The star of *182#, which StarHash's mark turns into: where its ink is in
/// the dialled type, which is high on the line and smaller than its box.
@MainActor
enum PhoneStar {
    static let size: CGFloat = 38
    /// What is dialled after it.
    static let rest = "182#"

    static let ink: CGRect = {
        let font = UIFont.systemFont(ofSize: size)
        var character = UniChar(42), glyph = CGGlyph()
        CTFontGetGlyphsForCharacters(font, &character, &glyph, 1)
        let box = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)
        // From the top of the line, where the font counts up from its foot.
        return CGRect(x: box.minX, y: font.ascender - box.maxY, width: box.width, height: box.height)
    }()

    /// The mark brought down to that size: its star is 721 of the artwork's
    /// 816 across.
    static var markScale: CGFloat { ink.width / (SplashMetrics.markSize * 721 / StarHashMarkShape.side) }
}

/// The Phone app's keypad with *182# on it, in the iPhone's own type and
/// colours rather than StarHash's: this is what is there today.
private struct PhoneKeypad: View {
    let dialled: Int
    let isStarHere: Bool
    let pressed: String?
    let hasCalled: Bool
    /// Whether the menus are over it. What was dialled stays above them.
    let isCovered: Bool
    let scene: Namespace.ID
    let onCall: () -> Void

    @State private var isDown = false

    private static let keys = [
        ("1", ""), ("2", "ABC"), ("3", "DEF"), ("4", "GHI"), ("5", "JKL"), ("6", "MNO"),
        ("7", "PQRS"), ("8", "TUV"), ("9", "WXYZ"), ("*", ""), ("0", "+"), ("#", ""),
    ]
    /// What it is drawn at; a shorter stage shrinks it.
    static let size = CGSize(width: 310, height: 492)
    private static let key: CGFloat = 74

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text(verbatim: "*")
                    .opacity(isStarHere ? 1 : 0)
                    .overlay(alignment: .topLeading) {
                        Color.clear
                            .frame(width: PhoneStar.ink.width, height: PhoneStar.ink.height)
                            .matchedGeometryEffect(id: StoryPart.star, in: scene, properties: .position)
                            .padding(.leading, PhoneStar.ink.minX)
                            .padding(.top, PhoneStar.ink.minY)
                    }
                Text(verbatim: String(PhoneStar.rest.prefix(dialled)))
            }
            .font(.system(size: PhoneStar.size, weight: .regular))
            .matchedGeometryEffect(id: StoryPart.code, in: scene, properties: .position)
            .frame(height: 50)
            keys
                .opacity(isCovered ? 0.28 : 1)
                .blur(radius: isCovered ? 3 : 0)
        }
        .foregroundStyle(OnboardingPalette.phoneText)
        .onChange(of: hasCalled) {
            guard hasCalled else { return }
            withAnimation(.easeOut(duration: 0.12)) { isDown = true } completion: {
                withAnimation(.spring(duration: 0.35, bounce: 0.4)) { isDown = false }
            }
        }
    }

    private var keys: some View {
        VStack(spacing: 0) {
            Text(verbatim: "Add Number")
                .font(.system(size: 15))
                .foregroundStyle(OnboardingPalette.phoneLink)
                .padding(.bottom, 12)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(Self.key), spacing: 24), count: 3), spacing: 9) {
                ForEach(Self.keys, id: \.0) { key in
                    VStack(spacing: -2) {
                        Text(verbatim: key.0)
                            .font(.system(size: key.0 == "*" ? 42 : 32, weight: .regular))
                            .frame(height: 38)
                            .offset(y: key.0 == "*" ? 7 : 0)
                        if !key.1.isEmpty {
                            Text(verbatim: key.1).font(.system(size: 9.5, weight: .bold)).kerning(1.4)
                        }
                    }
                    .frame(width: Self.key, height: Self.key)
                    .background(OnboardingPalette.phoneText.opacity(pressed == key.0 ? 0.16 : 0), in: Circle())
                    .background(OnboardingPalette.phoneKey, in: Circle())
                }
            }
            HStack(spacing: 24) {
                Color.clear.frame(width: Self.key, height: 1)
                Button(action: onCall) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 29))
                        .foregroundStyle(.white)
                        .frame(width: Self.key, height: Self.key)
                        .background(OnboardingPalette.phoneCall, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.onboardingCard)
                .scaleEffect(isDown ? 0.88 : 1)
                .opacity(isDown ? 0.75 : 1)
                .disabled(hasCalled)
                Image(systemName: "delete.left")
                    .font(.system(size: 23))
                    .foregroundStyle(OnboardingPalette.phoneText.opacity(0.55))
                    .frame(width: Self.key, height: Self.key)
            }
            .padding(.top, 9)
        }
    }
}

// MARK: - The carrier's menus

/// One of the carrier's menus as the iPhone puts it up: the carrier's own
/// text, a field for the answer, Cancel and Reply. In the iPhone's type,
/// and in English, as MTN writes it whatever StarHash's language.
private struct PhoneMenu: View {
    let index: Int
    let answer: String
    /// Whether another has come over it. What it asked is left, with the
    /// answer it was given beside it.
    let isAnswered: Bool
    let isReplying: Bool
    let scene: Namespace.ID

    /// What *182# opens, then Send Money, then who and how much, word for
    /// word as MTN has them (checked against a real one, 2026-12-26).
    private static let texts = [
        """
        0) MTN Packs
        1) Send Money
        2) Buy
        3) Pay Bill
        4) Bank Services
        5) Loans and Savings
        6) My MoMo Account
        7) Pending Approvals
        8) MoMoPay
        9) My
        n Next
        """,
        """
        1) MoMo User
        2) Send to eKash
        3) InternationalRemittances
        4) Cancel Voucher
        5) Display Voucher
        6) List Active Voucher
        7) Exit
        99) Back
        """,
        "Enter recipient's Mobile Number (Format 07xxxxxxxx)",
        "Enter amount to send",
    ]
    private static let lines: [CGFloat] = [11, 8, 2, 1]
    private static let line = UIFont.systemFont(ofSize: 16).lineHeight + 1

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // The number's is wrapped by hand beside its long answer.
                Text(verbatim: isAnswered && index == 2 ? "Enter recipient's\nMobile Number" : Self.texts[index])
                    .font(.system(size: 16))
                    .lineSpacing(1)
                    .fixedSize(horizontal: isAnswered, vertical: true)
                    .contentTransition(.identity)
                    // The top of it is left, once it is under another.
                    .frame(height: Self.line * min(Self.lines[index], isAnswered ? 2 : .infinity), alignment: .top)
                    .clipped()
                Spacer(minLength: 0)
                if isAnswered {
                    answerText
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(OnboardingPalette.phoneKey.opacity(0.7), in: Capsule())
                        .padding(.vertical, -3)
                }
            }
            .padding(.horizontal, 4)
            if !isAnswered {
                HStack(spacing: 0) {
                    answerText
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .frame(height: 42)
                .background(OnboardingPalette.phoneKey.opacity(0.7), in: Capsule())
                HStack(spacing: 8) {
                    button("Cancel")
                    button("Reply", isDown: isReplying)
                }
                .transition(.opacity.animation(.easeOut(duration: 0.15)))
            }
        }
        .foregroundStyle(OnboardingPalette.phoneText)
        .padding(16)
        .frame(width: 292, alignment: .leading)
        // Solid enough under the glass that the menus below stay behind it.
        .background(Color.starhashBackground.opacity(0.82), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .onboardingGlass(in: RoundedRectangle(cornerRadius: 30, style: .continuous))
    }

    private var answerText: some View {
        Text(verbatim: answer)
            .font(.system(size: 17).monospacedDigit())
            .fixedSize()
            .matchedGeometryEffect(id: StoryPart.answer(index), in: scene, properties: .position)
    }

    private func button(_ title: String, isDown: Bool = false) -> some View {
        Text(verbatim: title)
            .font(.system(size: 17, weight: .medium))
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(OnboardingPalette.phoneKey.opacity(isDown ? 1 : 0.7), in: Capsule())
            .scaleEffect(isDown ? 0.95 : 1)
            .opacity(isDown ? 0.6 : 1)
    }
}

// MARK: - The code

enum StoryMenus {
    /// What each menu is answered: Send Money, a MoMo user, whose number, how much.
    static let answers = ["1", "1", OnboardingSample.mama.destination, String(OnboardingSample.amount)]
}

/// What travels from one part of the story to the next.
enum StoryPart: Hashable {
    /// The splash's mark, and the star it turns into on the keypad.
    case mark, star
    /// What is dialled, from the keypad to where the code is.
    case code
    /// A menu's answer, from its field into the code.
    case answer(Int)
    /// The amount as it is said, and Pay's own, which it goes on to be.
    case said, amount

    /// The size it is said at.
    static let saidSize: CGFloat = 76
}

/// What is dialled: *182# to begin with, opened up by the answers, the
/// number and the amount marked.
private struct StoryCode: View {
    /// How many answers are in it.
    let count: Int
    let size: CGFloat
    let scene: Namespace.ID

    var body: some View {
        HStack(spacing: 0) {
            Text(verbatim: "*182")
            ForEach(0..<count, id: \.self) { index in
                HStack(spacing: 0) {
                    Text(verbatim: "*").transition(.opacity)
                    piece(index)
                        .matchedGeometryEffect(id: StoryPart.answer(index), in: scene, properties: .position)
                }
            }
            Text(verbatim: "#")
        }
        .font(.starhashFixed(size, weight: .semibold).monospacedDigit())
        .foregroundStyle(Color.starhashPrimaryText)
        .lineLimit(1)
        .fixedSize()
    }

    private func piece(_ index: Int) -> some View {
        let isMarked = index >= 2
        return Text(verbatim: StoryMenus.answers[index])
            .padding(.vertical, 3)
            .padding(.horizontal, isMarked ? 4 : 0)
            .background {
                if isMarked {
                    RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.pickerMatchBackground)
                }
            }
    }
}
