import StarHashKit
import SwiftUI
import UIKit

/// The owner's code while it is made: every module as it was and as it is,
/// and how it gets from one to the other.
///
/// The tree makes it. At every key it shivers and changes shape, and the
/// modules that key adds leave it as leaves, swirl out the way the tree
/// itself turns and land in their places, going from green to ink; a key
/// taken back calls them in again. What was already there and changes does
/// so in a ring going out from the tree. As the last ones land, one green
/// wave goes out over the whole code.
struct CodeTiles {
    enum Look: Equatable {
        /// Still to come: a dot.
        case waiting
        /// One of the code's light modules: the board shows.
        case light
        case dark
        /// The tree's crown seen from above, over a dark or a light one.
        case leaf, blossom
        case finder

        /// How much of its module's square it fills.
        var size: CGFloat {
            switch self {
            case .waiting: 0.24
            case .light: 0
            case .dark, .leaf, .blossom, .finder: 1
            }
        }

        var isCrown: Bool { self == .leaf || self == .blossom }
    }

    struct Tile {
        enum Way { case inPlace, out, back }

        /// What it leaves, and how much of its square that filled.
        var was: Look
        var wasSize: CGFloat
        var now: Look
        /// When it starts to change, and how it goes.
        var start = 0.0
        var way = Way.inPlace
        /// How far from the middle it leaves the tree, in modules.
        var takeoff = 0.0
        /// How far along it was when its module turned out a light one, so
        /// it is gone by the time it lands.
        var fadesFrom: Double?
        /// Picks its shade, as the tree picks it.
        let noise: Int
        /// 0 in the middle of the code, 1 in its corners.
        let away: Double

        /// From 0 to 1, where in its change it is.
        func progress(at clock: Double) -> Double {
            min(max((clock - start) / (way == .inPlace ? CodeTiles.change : CodeTiles.flight), 0), 1)
        }

        /// The size of what comes or goes in place.
        func sizeInPlace(_ progress: Double) -> CGFloat {
            guard now.size >= wasSize else { return wasSize * (1 - ease(progress)) }
            let from = was == .waiting ? wasSize : 0
            return from + (now.size - from) * pop(progress)
        }
    }

    private(set) var count = 0
    private(set) var tiles: [Tile] = []
    /// How much of the code is in.
    private(set) var share = 0.0
    /// When the last of them is done.
    private(set) var settles = 0.0
    /// The last key, which the tree shivers at.
    private(set) var touched = 0.0
    /// When the code comes whole and its wave goes out, nil when it was
    /// whole already or is not yet.
    private(set) var comesWhole: Double?
    /// Where each module comes in the order they are filled in: from the
    /// middle out, raggedly. The modules past `share` are still dots.
    private var order: [Double] = []

    static let change = 0.36
    static let flight = 0.62
    static let wave = 0.8
    /// The furthest a change in place, and a leaf, wait for their turn.
    private static let ring = 0.22
    private static let scatter = 0.16

    /// Changes to `modules` with `tree` on it. `share` is how much is in.
    mutating func show(_ modules: QRModules, tree: OwnerTree, share: Double, animated: Bool) {
        let clock = Date.now.timeIntervalSinceReferenceDate
        let before = self
        if modules.count != count { lay(out: modules.count) }
        self.share = share
        comesWhole = nil
        if animated {
            touched = clock
            settles = clock + Self.flight + Self.scatter
            if share == 1, before.share < 1 {
                comesWhole = clock + Self.flight
                settles = clock + Self.flight + Self.wave
            }
        }

        let crown = QRCrown(tree, count: count)
        let half = Float(count) / 2
        for index in tiles.indices {
            let row = index / count, column = index % count
            let x = Float(column) - half, z = Float(row) - half
            let dark = modules.isDark(row: row, column: column)
            let look: Look
            if modules.isFinder(row: row, column: column) {
                look = dark ? .finder : .light
            } else if order[index] >= share {
                look = .waiting
            } else if crown.column(x: x, z: z, dark: dark, noise: tiles[index].noise) != nil {
                look = dark ? .leaf : .blossom
            } else {
                look = dark ? .dark : .light
            }
            guard animated, !modules.isFinder(row: row, column: column) else {
                tiles[index].stay(look)
                continue
            }
            // On another size of code, on from what was in its place.
            if before.count != count, before.count > 0 {
                tiles[index].take(before.tiles[(row * before.count / count) * before.count + column * before.count / count])
            }
            guard tiles[index].now != look else { continue }
            let takeoff = 0.5 * Double(count) * tree.reach(towards: Double(atan2(z + 0.5, x + 0.5)))
            tiles[index].turn(to: look, at: clock, ring: Self.ring, scatter: Self.scatter, takeoff: takeoff)
        }
    }

    /// A blank code of `count` modules a side.
    private mutating func lay(out count: Int) {
        self.count = count
        let middle = Double(count - 1) / 2
        tiles = (0..<count * count).map { index in
            let row = index / count, column = index % count
            let away = hypot(Double(row) - middle, Double(column) - middle) / (middle * 1.42)
            return Tile(was: .waiting, wasSize: Look.waiting.size, now: .waiting, noise: QRModules.noise(row: row, column: column), away: away)
        }
        order = Array(repeating: 0, count: tiles.count)
        let places = tiles.map { 0.5 * $0.away + 0.5 * Double($0.noise) / 1024 }
        for (place, index) in places.indices.sorted(by: { places[$0] < places[$1] }).enumerated() {
            order[index] = Double(place) / Double(places.count)
        }
    }
}

private extension CodeTiles.Tile {
    mutating func stay(_ look: CodeTiles.Look) {
        (was, wasSize, now, start, way, fadesFrom) = (look, look.size, look, 0, .inPlace, nil)
    }

    mutating func take(_ tile: Self) {
        (was, wasSize, now, start, way, fadesFrom) = (tile.was, tile.wasSize, tile.now, tile.start, tile.way, tile.fadesFrom)
        takeoff = tile.takeoff
    }

    /// Changes to `look`, on from whatever it is in the middle of.
    mutating func turn(to look: CodeTiles.Look, at clock: Double, ring: Double, scatter: Double, takeoff: Double) {
        let done = progress(at: clock)
        let wait = Double(noise) / 1024 * scatter
        switch way {
        case .out where done > 0 && done < 1:
            if look == .waiting, now != .light {
                // Called back from where it is.
                (was, now, way) = (now, look, .back)
                start = clock - (1 - done) * CodeTiles.flight
            } else if look == .waiting {
                stay(look)
            } else {
                // It lands as what its module is by then.
                now = look
                fadesFrom = look == .light ? done : nil
            }
            return
        case .back where done < 1 && look == .dark:
            (now, way, fadesFrom) = (look, .out, nil)
            start = clock - (1 - done) * CodeTiles.flight
            return
        case .inPlace:
            // What shows now is what it leaves.
            if now.size >= wasSize {
                wasSize = sizeInPlace(done)
                was = now
            } else if done < 1 {
                wasSize = sizeInPlace(done)
            } else {
                (was, wasSize) = (now, now.size)
            }
        case .out, .back:
            (was, wasSize) = (now, now.size)
            if way == .out, done == 0 { (was, wasSize) = (.waiting, CodeTiles.Look.waiting.size) }
        }

        fadesFrom = nil
        self.takeoff = takeoff
        if now == .waiting, look == .dark {
            (way, start) = (.out, clock + wait)
        } else if now == .dark, look == .waiting {
            (way, start) = (.back, clock + wait / 2)
        } else {
            (way, start) = (.inPlace, clock + ring * away)
        }
        now = look
    }
}

/// Quick, then settling.
private func ease(_ time: Double) -> Double { 1 - pow(1 - time, 3) }

/// The same, a little past the end and back.
private func pop(_ time: Double) -> Double {
    let past = 1.7
    return 1 + (past + 1) * pow(time - 1, 3) + past * pow(time - 1, 2)
}

/// 1 at `distance` 0, and next to nothing `width` or two from it.
private func bump(_ distance: Double, width: Double) -> Double {
    let height = exp(-(distance * distance) / (width * width))
    return height < 0.03 ? 0 : height
}

// MARK: - Drawing them

/// The tiles as the board shows them from straight above: laid out and
/// coloured as the tree is when it lies flat (`QRTreeScene`). A UIKit view,
/// as the tree's is, so as the keyboard comes and goes its picture is
/// resized along with it; a SwiftUI drawing is at its new size at once.
struct CodeTilesView: UIViewRepresentable {
    let tiles: CodeTiles
    let palette: QRPalette
    /// Reduce Motion: no wave over the dots while there is more to enter.
    let isStill: Bool

    func makeUIView(context: Context) -> CodeTilesDrawing { CodeTilesDrawing() }

    func updateUIView(_ view: CodeTilesDrawing, context: Context) {
        view.show(tiles, palette: palette, isStill: isStill)
    }

    static func dismantleUIView(_ view: CodeTilesDrawing, coordinator: ()) {
        view.stop()
    }
}

final class CodeTilesDrawing: UIView {
    private var tiles = CodeTiles()
    private var palette = QRPalette.light
    private var isStill = true
    private var drawnSize = CGSize.zero
    private var colours: [Shade: CGColor] = [:]
    /// Draws every frame while the tiles are changing, half of them while
    /// the dots wait, and none once the code is whole.
    private var frames: CADisplayLink?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        layer.drawsAsynchronously = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Made in code") }

    func show(_ tiles: CodeTiles, palette: QRPalette, isStill: Bool) {
        self.tiles = tiles
        self.palette = palette
        self.isStill = isStill
        colours = [:]
        setNeedsDisplay()
        run()
    }

    // MARK: Frames

    private var isChanging: Bool { tiles.settles > Date.now.timeIntervalSinceReferenceDate }
    private var isWaiting: Bool { !isStill && tiles.count > 0 && tiles.share < 1 }

    private func run() {
        guard window != nil, isChanging || isWaiting else { return }
        if frames == nil {
            let frames = CADisplayLink(target: self, selector: #selector(step))
            frames.add(to: .main, forMode: .common)
            self.frames = frames
        }
        frames?.preferredFramesPerSecond = isChanging ? 60 : 30
    }

    func stop() {
        frames?.invalidate()
        frames = nil
    }

    @objc private func step() {
        setNeedsDisplay()
        if isChanging { return }
        if isWaiting { frames?.preferredFramesPerSecond = 30 } else { stop() }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { stop() } else { run() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != drawnSize else { return }
        drawnSize = bounds.size
        setNeedsDisplay()
    }

    // MARK: A frame

    /// One shade of tile, `green` fifths of the way to a leaf.
    private struct Shade: Hashable {
        let look: CodeTiles.Look
        let shade: Int
        let green: Int
    }

    private struct Square {
        let centre: CGPoint
        let side: CGFloat
        var turn = 0.0
    }

    /// From the board up: the dots and what is being covered, what covers
    /// it, the leaves in the air, and the crown they leave from under.
    private enum Layer: Int, CaseIterable { case under, over, air, crownUnder, crownOver }

    override func draw(_ rect: CGRect) {
        guard tiles.count > 0, let context = UIGraphicsGetCurrentContext() else { return }
        let clock = Date.now.timeIntervalSinceReferenceDate
        let count = CGFloat(tiles.count), border = CGFloat(QRTreeScene.border)
        let module = min(bounds.width, bounds.height) / ((count + border * 2) * CGFloat(QRTreeScene.margin))
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        let board = module * (count + border * 2)
        context.setFillColor(palette.ground[0].cgColor)
        context.fill(CGRect(x: middle.x - board / 2, y: middle.y - board / 2, width: board, height: board))

        // One fill to a shade in each layer, so a whole code is a handful.
        var layers = Array(repeating: [Shade: [Square]](), count: Layer.allCases.count)
        func add(_ look: CodeTiles.Look, _ noise: Int, _ square: Square, green: Double = 0, to layer: Layer) {
            guard square.side > 0, let shades = shades(look) else { return }
            let green = Int((min(max(green, 0), 1) * 5).rounded())
            layers[layer.rawValue][Shade(look: look, shade: noise % shades.count, green: green), default: []].append(square)
        }

        // The wave over the whole code, and the one over the dots.
        let wave = tiles.comesWhole.map { (clock - $0) / CodeTiles.wave * 1.5 - 0.2 }
        let idle = isStill ? -9 : clock.truncatingRemainder(dividingBy: 3) / 1.9 * 1.5 - 0.2
        let shiver = clock - tiles.touched

        for (index, tile) in tiles.tiles.enumerated() {
            // From the middle of the code, in modules.
            let x = Double(index % tiles.count) + 0.5 - Double(tiles.count) / 2
            let y = Double(index / tiles.count) + 0.5 - Double(tiles.count) / 2
            let home = CGPoint(x: middle.x + x * module, y: middle.y + y * module)
            let progress = tile.progress(at: clock)

            func dot(_ part: Double) {
                let lit = bump(idle - tile.away, width: 0.13)
                add(.waiting, tile.noise, Square(centre: home, side: module * (CodeTiles.Look.waiting.size + 0.22 * lit) * part), green: lit, to: .under)
            }

            if tile.way != .inPlace, progress < 1 {
                let look = tile.way == .out ? tile.now : tile.was
                let along = tile.way == .out ? progress : 1 - progress
                // Its dot is there until it is all but down.
                dot(min(1, (1 - along) / 0.2))
                guard along > 0 else { continue }
                let near = ease(along), far = hypot(x, y)
                let reach = min(tile.takeoff, far) + (far - min(tile.takeoff, far)) * near
                let turn = (1 - near) * (1 + 0.5 * Double(tile.noise) / 1024)
                let angle = atan2(y, x) + turn
                var size = (0.35 + 0.65 * pop(along)) * min(1, along / 0.1)
                if let from = tile.fadesFrom { size *= max(0, 1 - (along - from) / (1 - from)) }
                add(look == .light ? .dark : look, tile.noise, Square(
                    centre: CGPoint(x: middle.x + cos(angle) * reach * module, y: middle.y + sin(angle) * reach * module),
                    side: module * size, turn: turn * 1.6
                ), green: min(1, (1 - along) / 0.5), to: .air)
                continue
            }

            let under = tile.now.isCrown ? Layer.crownUnder : .under, over = tile.now.isCrown ? Layer.crownOver : .over
            if tile.way == .inPlace, progress < 1 {
                let grows = tile.now.size >= tile.wasSize
                let covered = grows ? tile.was : tile.now, moving = grows ? tile.now : tile.was
                if covered == .waiting { dot(1) } else {
                    add(covered, tile.noise, Square(centre: home, side: module * (grows ? tile.wasSize : tile.now.size)), to: under)
                }
                add(moving, tile.noise, Square(centre: home, side: module * tile.sizeInPlace(progress)), green: moving == .dark ? 1 - progress : 0, to: over)
                continue
            }

            guard tile.now != .waiting else { dot(1); continue }
            var size = 1.0, green = 0.0
            if let wave {
                let lit = bump(wave - tile.away, width: 0.17)
                green = tile.now.isCrown ? 0 : lit
                if tile.now != .finder { size -= 0.34 * lit }
            } else if tile.now.isCrown {
                let time = (shiver - tile.away * 0.3) / 0.34
                if time > 0, time < 1 { size -= 0.24 * sin(time * .pi) * (1 - time) }
            }
            add(tile.now, tile.noise, Square(centre: home, side: module * size), green: green, to: under)
        }

        for layer in layers {
            for (shade, squares) in layer {
                for square in squares { Self.add(square, to: context) }
                context.setFillColor(colour(shade))
                context.fillPath()
            }
        }
    }

    private static func add(_ square: Square, to context: CGContext) {
        let half = square.side / 2
        guard square.turn != 0 else {
            return context.addRect(CGRect(x: square.centre.x - half, y: square.centre.y - half, width: square.side, height: square.side))
        }
        let along = cos(square.turn) * half, across = sin(square.turn) * half
        context.addLines(between: [
            CGPoint(x: square.centre.x - along + across, y: square.centre.y - across - along),
            CGPoint(x: square.centre.x + along + across, y: square.centre.y + across - along),
            CGPoint(x: square.centre.x + along - across, y: square.centre.y + across + along),
            CGPoint(x: square.centre.x - along - across, y: square.centre.y - across + along),
        ])
        context.closePath()
    }

    /// The shades a look comes in, or nil where the board shows.
    private func shades(_ look: CodeTiles.Look) -> [UIColor]? {
        switch look {
        case .light: nil
        case .waiting: [palette.finder.withAlphaComponent(0.28)]
        case .finder: [palette.finder]
        case .dark: palette.ink
        case .leaf: palette.leaves
        case .blossom: palette.blossom
        }
    }

    private func colour(_ shade: Shade) -> CGColor {
        if let made = colours[shade] { return made }
        let plain = shades(shade.look)?[shade.shade] ?? .clear
        let leaf = palette.leaves[shade.shade % palette.leaves.count]
        let made = shade.green == 0 ? plain.cgColor : plain.mixed(with: leaf, by: CGFloat(shade.green) / 5).cgColor
        colours[shade] = made
        return made
    }
}

private extension UIColor {
    func mixed(with other: UIColor, by part: CGFloat) -> UIColor {
        var (r, g, b, a) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        var (r2, g2, b2, a2) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        getRed(&r, green: &g, blue: &b, alpha: &a)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r + (r2 - r) * part, green: g + (g2 - g) * part, blue: b + (b2 - b) * part, alpha: a + (a2 - a) * part)
    }
}
