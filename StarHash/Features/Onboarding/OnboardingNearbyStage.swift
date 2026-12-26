import StarHashKit
import SwiftUI

/// What Nearby is for: a few streets with three shops paid before, and the
/// owner as a dot that a finger walks about. Up to a shop, a tap is felt
/// and it comes up under the map as it does in Pay, in the recipient list's
/// Nearby section, where a tap pays it. The dot walks to the first one by
/// itself.
struct OnboardingNearbyStage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where the owner is, in fractions of the map.
    @State private var you = UnitPoint(x: 0.5, y: 0.86)
    @State private var near: Int?
    /// Held by a finger, so the walk by itself is off.
    @State private var isHeld = false
    @State private var walk: Task<Void, Never>?
    /// The shop tapped, while the iPhone's prompt is up.
    @State private var calling: Recipient?

    private struct Shop {
        let recipient: Recipient
        let place: UnitPoint
    }

    private static let shops = [
        Shop(recipient: OnboardingSample.coffee, place: UnitPoint(x: 0.2, y: 0.32)),
        Shop(recipient: OnboardingSample.market, place: UnitPoint(x: 0.78, y: 0.24)),
        Shop(recipient: OnboardingSample.pharmacy, place: UnitPoint(x: 0.74, y: 0.76)),
    ]
    /// How close counts as there, in points.
    private static let reach: CGFloat = 58
    private static let mapHeight: CGFloat = 230

    var body: some View {
        VStack(spacing: 14) {
            GeometryReader { proxy in map(in: proxy.size) }
                .frame(height: Self.mapHeight)
            suggestion
        }
        .onboardingPrompt(calling: $calling, amount: OnboardingSample.amount)
        .dynamicTypeSize(.large)
        .frame(maxWidth: OnboardingMetrics.stageWidth)
        .padding(.horizontal, OnboardingMetrics.stagePadding)
        .task {
            OnboardingHaptics.shared.prepare()
            guard !reduceMotion else {
                you = beside(0)
                near = 0
                return
            }
            guard walk == nil else { return }
            walk = Task { await walkToFirst() }
        }
        .onDisappear { walk?.cancel() }
    }

    // MARK: The map

    private func map(in size: CGSize) -> some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        return ZStack {
            StreetBlocks().fill(Color.starhashCard)
            lens
                .position(point(you, in: size))
            ForEach(Self.shops.indices, id: \.self) { index in
                shop(index)
                    .position(point(Self.shops[index].place, in: size))
            }
            dot
                .position(point(you, in: size))
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.starhashOutline, lineWidth: 1))
        .contentShape(shape)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    walk?.cancel()
                    if !isHeld {
                        isHeld = true
                        OnboardingHaptics.shared.key(0.5)
                    }
                    let place = UnitPoint(
                        x: min(max(value.location.x / size.width, 0.05), 0.95),
                        y: min(max(value.location.y / size.height, 0.08), 0.92)
                    )
                    // A press far off walks there; a drag stays under the finger.
                    withAnimation(.interactiveSpring(response: 0.22)) { you = place }
                    arrive(in: size)
                }
                .onEnded { _ in isHeld = false }
        )
        .accessibilityElement()
        .accessibilityLabel(String(starhash: "Nearby"))
        .accessibilityValue(near.map { Self.shops[$0].recipient.shownName } ?? "")
        .accessibilityAdjustableAction { direction in
            let count = Self.shops.count
            let next = ((near ?? -1) + (direction == .increment ? 1 : count - 1) + count) % count
            walk?.cancel()
            you = beside(next)
            near = next
        }
    }

    private func shop(_ index: Int) -> some View {
        let isNear = near == index
        // The storefront every shop has in StarHash.
        return Image(symbol: "storefront")
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(isNear ? Color.starhashOnInk : Color.starhashPrimaryText)
            .frame(width: 48, height: 48)
            .onboardingGlass(in: RoundedRectangle(cornerRadius: 15, style: .continuous), isChosen: isNear)
            .scaleEffect(isNear ? 1.14 : 1)
            .animation(.spring(duration: 0.4, bounce: 0.45), value: isNear)
    }

    /// Round the owner, a lens of clear glass as wide as "there" is, the
    /// streets bending under it.
    private var lens: some View {
        Color.clear
            .frame(width: Self.reach * 1.7, height: Self.reach * 1.7)
            .onboardingGlass(in: Circle())
            .scaleEffect(isHeld ? 1.1 : 1)
            .animation(.spring(duration: 0.3, bounce: 0.4), value: isHeld)
    }

    /// The owner: a dot in the accent, ringed in the page's colour.
    private var dot: some View {
        Circle()
            .fill(.starhashAccentLit)
            .frame(width: 22, height: 22)
            .overlay(Circle().strokeBorder(Color.starhashBackground, lineWidth: 4))
            .shadow(color: .black.opacity(0.14), radius: 7, y: 4)
            .scaleEffect(isHeld ? 1.25 : 1)
            .animation(.spring(duration: 0.3, bounce: 0.4), value: isHeld)
    }

    // MARK: Who was paid here

    private var suggestion: some View {
        ZStack {
            if let near {
                VStack(spacing: 10) {
                    OnboardingRecipientSection(section: "Nearby", recipients: [Self.shops[near].recipient], calling: $calling)
                        .id(near)
                    PickerTotalBar(amount: OnboardingSample.amount)
                }
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.92)))
            } else {
                Text("Drag the dot to a shop")
                    .font(.starhashFixed(15))
                    .foregroundStyle(Color.starhashSecondaryText)
                    .lineLimit(1)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 190, alignment: near == nil ? .center : .top)
    }

    // MARK: Walking

    private func point(_ place: UnitPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: place.x * size.width, y: place.y * size.height)
    }

    /// In front of a shop, not on it.
    private func beside(_ index: Int) -> UnitPoint {
        let place = Self.shops[index].place
        return UnitPoint(x: place.x + 0.08, y: place.y + 0.17)
    }

    /// The shop within reach, if any, felt as it is reached.
    private func arrive(in size: CGSize) {
        let here = point(you, in: size)
        let found = Self.shops.indices
            .map { ($0, hypot(point(Self.shops[$0].place, in: size).x - here.x, point(Self.shops[$0].place, in: size).y - here.y)) }
            .filter { $0.1 < Self.reach }
            .min { $0.1 < $1.1 }?.0
        guard found != near else { return }
        withAnimation(.spring(duration: 0.4, bounce: 0.3)) { near = found }
        if found != nil { OnboardingHaptics.shared.land() }
    }

    private func walkToFirst() async {
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled else { return }
        withAnimation(.easeInOut(duration: 1.1)) { you = beside(0) }
        try? await Task.sleep(for: .seconds(0.85))
        guard !Task.isCancelled else { return }
        withAnimation(.spring(duration: 0.4, bounce: 0.3)) { near = 0 }
        OnboardingHaptics.shared.land()
    }
}

/// City blocks between a few streets, uneven as Kigali's are.
private struct StreetBlocks: Shape {
    func path(in rect: CGRect) -> Path {
        let columns: [(CGFloat, CGFloat)] = [(-0.05, 0.36), (0.43, 0.6), (0.67, 1.05)]
        let rows: [[(CGFloat, CGFloat)]] = [
            [(-0.05, 0.44), (0.56, 1.05)],
            [(-0.05, 0.28), (0.4, 0.7), (0.82, 1.05)],
            [(-0.05, 0.5), (0.62, 1.05)],
        ]
        var path = Path()
        for (column, blocks) in zip(columns, rows) {
            for block in blocks {
                path.addRoundedRect(
                    in: CGRect(
                        x: rect.minX + column.0 * rect.width, y: rect.minY + block.0 * rect.height,
                        width: (column.1 - column.0) * rect.width, height: (block.1 - block.0) * rect.height
                    ),
                    cornerSize: CGSize(width: 14, height: 14), style: .continuous
                )
            }
        }
        return path
    }
}
