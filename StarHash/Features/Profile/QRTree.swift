import CoreImage.CIFilterBuiltins
import SceneKit
import StarHashKit
import SwiftUI
import UIKit

/// The owner's code as a little voxel tree, after the owner's reference (a
/// 3D QR code by reactiive): the code's modules laid out as tiles on a
/// board, with a tree standing on them whose crown is a block of columns,
/// one per module. The tree's size and shape are its owner's alone
/// (`OwnerTree`). Laid flat (`showsCode`) the camera is straight overhead,
/// where every column's top is its module's colour, so it is the code
/// itself, square and ready to scan. Stood up, the camera swings down to
/// above the corner and the board turns slowly on its axis,
/// counterclockwise; laid flat again, that turn carries on into place.
/// `OwnerCodeView` says which, and draws the code while it is being made.
///
/// Two colours and the tree: the tree is the accent's greens, and the rest
/// of the code is the near black on white in light mode and white on the
/// near black in dark, a board in the cards' colour on the page.
///
/// The code is drawn on its own with nothing behind it: no card, no words.
struct QRTreeView: View {
    let text: String
    let tree: OwnerTree
    let showsCode: Bool
    /// Called once the code is on screen, each time it is another one.
    let onDrawn: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var scene: QRTreeScene?

    /// What the scene is built from: a new code or the other appearance
    /// builds it again.
    private struct Build: Equatable {
        let text: String
        let tree: OwnerTree
        let dark: Bool
    }

    var body: some View {
        Color.clear
            .overlay {
                if let scene {
                    QRTreeSceneView(scene: scene, showsCode: showsCode, animated: !reduceMotion, onDrawn: onDrawn)
                }
            }
            .task(id: Build(text: text, tree: tree, dark: colorScheme == .dark)) {
                scene = QRTreeScene(text: text, tree: tree, dark: colorScheme == .dark)
            }
    }
}

/// The scene in a SceneKit view, clear over the page.
private struct QRTreeSceneView: UIViewRepresentable {
    let scene: QRTreeScene
    let showsCode: Bool
    let animated: Bool
    let onDrawn: () -> Void

    func makeCoordinator() -> FirstFrame { FirstFrame() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero, options: nil)
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.isUserInteractionEnabled = false
        view.preferredFramesPerSecond = 60
        put(in: view, context: context)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        if view.scene !== scene.scene { return put(in: view, context: context) }
        scene.show(code: showsCode, animated: animated)
    }

    private func put(in view: SCNView, context: Context) {
        view.scene = scene.scene
        view.pointOfView = scene.cameraNode
        // Playing, so the board's turning draws every frame; 60 a second is
        // plenty for something this slow.
        view.isPlaying = true
        scene.show(code: showsCode, animated: animated)
        context.coordinator.wait(for: view, then: onDrawn)
    }

    /// Says when a scene has been drawn for the first time, which is a
    /// moment after it is put in the view.
    @MainActor
    final class FirstFrame: NSObject, SCNSceneRendererDelegate {
        private weak var view: SCNView?
        private var onDrawn: (() -> Void)?

        func wait(for view: SCNView, then onDrawn: @escaping () -> Void) {
            self.view = view
            self.onDrawn = onDrawn
            view.delegate = self
        }

        nonisolated func renderer(_ renderer: any SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
            let drawn = ObjectIdentifier(scene)
            Task { @MainActor in
                guard let view, let onDrawn, view.scene.map(ObjectIdentifier.init) == drawn else { return }
                view.delegate = nil
                self.onDrawn = nil
                // Drawn, and then shown.
                try? await Task.sleep(for: .milliseconds(60))
                onDrawn()
            }
        }
    }
}

/// The board, the tree and the camera rig. One geometry for all of it,
/// with one material per colour, so the whole tree is a handful of draw
/// calls however many modules the code has.
@MainActor
final class QRTreeScene {
    let scene = SCNScene()
    let cameraNode = SCNNode()

    private let yaw = SCNNode()
    private let pitch = SCNNode()
    /// The board and the tree, which turn while it stands as a tree.
    private let spinner = SCNNode()
    private let camera = SCNCamera()
    private let shadow = SCNNode()
    private var isShowingCode: Bool?

    /// The camera's two poses: over the code's bottom left corner, looking
    /// down at the tree, and straight overhead, where the board reads as
    /// the code. The tree's pose turns the board a quarter turn's half, so
    /// the swing is one easy turn and tilt, as the reference's.
    private struct Pose {
        var yaw: Float
        var pitch: Float
        var scale: Double
    }

    private var treePose = Pose(yaw: -.pi / 4, pitch: -0.6155, scale: 1)
    private var codePose = Pose(yaw: 0, pitch: -.pi / 2, scale: 1)

    private let palette: QRPalette

    init?(text: String, tree: OwnerTree, dark: Bool) {
        guard let modules = QRModules(text: text) else { return nil }
        palette = dark ? .dark : .light
        build(modules, tree: tree)
    }

    /// Swings to the code or back to the tree.
    func show(code: Bool, animated: Bool) {
        guard isShowingCode != code else { return }
        let first = isShowingCode == nil
        isShowingCode = code
        let pose = code ? codePose : treePose
        let duration = animated && !first ? Self.swing : 0
        if code {
            settle(over: duration)
        } else if animated {
            spin(easingIn: !first)
        }
        SCNTransaction.begin()
        SCNTransaction.animationDuration = duration
        SCNTransaction.animationTimingFunction = Self.swingTiming
        yaw.eulerAngles.y = pose.yaw
        pitch.eulerAngles.x = pose.pitch
        camera.orthographicScale = pose.scale
        shadow.opacity = code ? 0 : 1
        SCNTransaction.commit()
    }

    // MARK: Turning

    private static let spinKey = "spin"
    private static let settleKey = "settle"
    /// One full turn, in seconds: slow enough to read as the tree turning
    /// on its own, not as a loading spinner.
    private static let turn: TimeInterval = 14
    /// The swing between the tree and the code, and its one curve: under
    /// way at once and easing out, shared by the camera and the board, so
    /// the camera's turn and the board's cancel exactly and the code turns
    /// one way only, with no overshoot to come back from.
    private static let swing: TimeInterval = 1
    private static let swingTiming = CAMediaTimingFunction(controlPoints: 0.3, 0.1, 0.2, 1)

    /// Turns the board counterclockwise, seen from above, round and round;
    /// coming back from the code, it eases up to speed first.
    private func spin(easingIn: Bool) {
        spinner.removeAction(forKey: Self.spinKey)
        spinner.removeAnimation(forKey: Self.settleKey)
        let round = SCNAction.repeatForever(.rotateBy(x: 0, y: 2 * .pi, z: 0, duration: Self.turn))
        guard easingIn else {
            spinner.runAction(round, forKey: Self.spinKey)
            return
        }
        // An ease-in ends at about 1.7 times its average speed: this far
        // over this long, it meets the turning speed as it hands over.
        let ramp: TimeInterval = 1.2
        let speed = 2 * Double.pi / Self.turn
        let start = SCNAction.rotateBy(x: 0, y: CGFloat(speed * ramp / 1.7), z: 0, duration: ramp)
        start.timingMode = .easeIn
        spinner.runAction(.sequence([start, round]), forKey: Self.spinKey)
    }

    /// Carries the turning on, the same way, to where the code lies square
    /// and upright on screen, as the camera rises: the board never stops
    /// dead and never turns back. Where the code shows now is the board's
    /// angle against the camera's; it lands on the next quarter turn on
    /// from there, at least a fifth of one on so it is still clearly
    /// moving. A code reads at any quarter turn.
    private func settle(over duration: TimeInterval) {
        // With nothing to carry on from, the right way up.
        guard duration > 0 else {
            spinner.removeAction(forKey: Self.spinKey)
            return spinner.eulerAngles.y = codePose.yaw
        }
        let angle = Double(spinner.presentation.eulerAngles.y)
        spinner.removeAction(forKey: Self.spinKey)
        spinner.removeAnimation(forKey: Self.settleKey)
        let quarter = Double.pi / 2
        let shown = angle - Double(treePose.yaw)
        let landing = ((shown + quarter * 0.2) / quarter).rounded(.up) * quarter
        let target = landing + Double(codePose.yaw)
        spinner.eulerAngles.y = Float(target)
        // The angle itself, from here to there, so it turns the long way
        // round when that is the way it was going.
        let turn = CABasicAnimation(keyPath: "eulerAngles.y")
        turn.fromValue = angle
        turn.toValue = target
        turn.duration = duration
        turn.timingFunction = Self.swingTiming
        spinner.addAnimation(turn, forKey: Self.settleKey)
    }

    // MARK: Building

    /// The light modules round the code on the board, and how much more
    /// than the board the camera sees when it is flat.
    static let border = 2
    static let margin = 1.005

    private func build(_ modules: QRModules, tree: OwnerTree) {
        let border = Self.border
        let count = modules.count
        let side = count + border * 2
        let half = Float(side) / 2

        let crown = QRCrown(tree, count: count)
        var mesh = VoxelMesh()

        for row in 0..<side {
            for column in 0..<side {
                let x = Float(column) - half
                let z = Float(row) - half
                let qrRow = row - border, qrColumn = column - border
                let inCode = (0..<count).contains(qrRow) && (0..<count).contains(qrColumn)
                let dark = inCode && modules.isDark(row: qrRow, column: qrColumn)
                let finder = inCode && modules.isFinder(row: qrRow, column: qrColumn)
                let noise = QRModules.noise(row: qrRow, column: qrColumn)

                // The ground: every module a tile, the code's light ones
                // low and the dark ones raised, the finders a step more,
                // in the page's two colours.
                if dark {
                    let height: Float = finder ? 1.3 : 1.0
                    let top = finder ? palette.finder : palette.ink[noise % palette.ink.count]
                    mesh.box(x: x, z: z, bottom: 0, top: height, colours: .init(top: top, left: palette.inkSide, right: palette.inkShade))
                } else {
                    let top = palette.ground[noise % palette.ground.count]
                    mesh.box(x: x, z: z, bottom: 0, top: 0.6, colours: .init(top: top, left: palette.groundSide, right: palette.groundShade))
                }

                // The crown, over the code's middle: a column on every
                // module under it, its top the module's colour, so straight
                // down it reads as the code. The light ones sit a step or
                // two lower, pale as blossom; the sides are all leaves.
                guard inCode, !finder, let (bottom, top) = crown.column(x: x, z: z, dark: dark, noise: noise) else { continue }
                let colours = dark
                    ? VoxelMesh.Colours(top: palette.leaves[noise % palette.leaves.count], left: palette.leafSide, right: palette.leafShade)
                    : VoxelMesh.Colours(top: palette.blossom[noise % palette.blossom.count], left: palette.leafSide, right: palette.leafShade)
                mesh.box(x: x, z: z, bottom: bottom, top: top, colours: colours)
            }
        }

        // The trunk, two modules square, from the ground into the crown.
        for (dx, dz) in [(-1, -1), (0, -1), (-1, 0), (0, 0)] {
            mesh.box(x: Float(dx), z: Float(dz), bottom: 0.6, top: crown.centre, colours: .init(top: palette.bark, left: palette.bark, right: palette.barkShade))
        }

        let board = SCNNode(geometry: mesh.geometry())
        spinner.addChildNode(board)
        scene.rootNode.addChildNode(spinner)

        // A soft shadow under the board while it stands as a tree.
        let plane = SCNPlane(width: CGFloat(side) * 1.5, height: CGFloat(side) * 1.5)
        let material = SCNMaterial()
        material.diffuse.contents = Self.shadowImage(strength: palette.shadow)
        material.lightingModel = .constant
        material.writesToDepthBuffer = false
        material.blendMode = .alpha
        plane.materials = [material]
        shadow.geometry = plane
        shadow.eulerAngles.x = -.pi / 2
        shadow.position = SCNVector3(0, -Float(side) * 0.32, 0)
        shadow.renderingOrder = -1
        scene.rootNode.addChildNode(shadow)

        // The camera on a two-jointed arm round a point above the board.
        // Orthographic, so overhead every tile is the same size and the
        // code is square.
        let crownTop = crown.centre + crown.height * 0.95 + 1
        let tilt = Float(0.6155)
        let boardHalf = half * Float(2).squareRoot()
        let lowest = -boardHalf * sin(tilt) - Float(side) * 0.32 * cos(tilt) * 0.4
        let highest = max(boardHalf * sin(tilt), crownTop * cos(tilt))
        let target = SCNNode()
        target.position = SCNVector3(0, (lowest + highest) / 2 / cos(tilt), 0)
        scene.rootNode.addChildNode(target)
        target.addChildNode(yaw)
        yaw.addChildNode(pitch)
        pitch.addChildNode(cameraNode)
        camera.usesOrthographicProjection = true
        camera.zNear = 0.1
        camera.zFar = Double(side) * 10
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, Float(side) * 3)
        treePose.scale = Double(max(boardHalf, (highest - lowest) / 2) * 1.04)
        codePose.scale = Double(half) * Self.margin
    }

    /// A round black fade, for the shadow.
    private static func shadowImage(strength: CGFloat) -> UIImage {
        let size = CGSize(width: 128, height: 128)
        return UIGraphicsImageRenderer(size: size).image { context in
            let colours = [UIColor.black.withAlphaComponent(strength).cgColor, UIColor.black.withAlphaComponent(0).cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colours, locations: [0, 1]) else { return }
            let centre = CGPoint(x: 64, y: 64)
            context.cgContext.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: 64, options: [])
        }
    }
}

/// The tree's crown on a code of so many modules: a ball over the middle of
/// the board, as wide, as tall and as bumpy as its owner's tree
/// (`OwnerTree`), held up on a trunk.
struct QRCrown {
    private let tree: OwnerTree
    private let count: Float
    let height: Float
    let trunk: Float
    let centre: Float

    init(_ tree: OwnerTree, count: Int) {
        self.tree = tree
        self.count = Float(count)
        height = Float(count) * Float(tree.height)
        trunk = Float(count) * Float(tree.trunk)
        centre = trunk + height * 0.78
    }

    /// From where to where it stands on the module whose corner is at `x`
    /// and `z` from the board's middle, or nil past its edge.
    func column(x: Float, z: Float, dark: Bool, noise: Int) -> (bottom: Float, top: Float)? {
        let dx = x + 0.5, dz = z + 0.5
        let edge = count * Float(tree.reach(towards: Double(atan2(dz, dx))))
        let out = (dx * dx + dz * dz).squareRoot() / edge
        guard out < 1 else { return nil }
        let rise = height * (1 - out * out).squareRoot()
        var top = (centre + rise * 0.95 + Float(noise % 3) * 0.5).rounded()
        let bottom = max(trunk, (centre - rise * 0.75).rounded())
        if !dark { top -= Float(1 + noise % 2) }
        return top > bottom + 0.5 ? (bottom, top) : nil
    }
}

/// The tree's colours, one set per appearance. Straight down only the tops
/// show, so every top is clearly one of the code's two colours: in light
/// mode the dark modules are the near black (and the tree's deeper greens)
/// and the light ones white (and pale blossom); in dark mode the code turns
/// over, its dark modules white (and the bright greens) on the near black
/// (and the deepest greens). A scanner tells them apart either way. The
/// sides, which only the tree's pose shows, are free to be the accent.
struct QRPalette {
    var ground: [UIColor]
    var groundSide: UIColor
    var groundShade: UIColor
    var ink: [UIColor]
    var inkSide: UIColor
    var inkShade: UIColor
    var finder: UIColor
    var leaves: [UIColor]
    var blossom: [UIColor]
    var leafSide = UIColor(rgb: 0x64D27B)
    var leafShade = UIColor(rgb: 0x4FB066)
    var bark = UIColor(rgb: 0x6B4429)
    var barkShade = UIColor(rgb: 0x4E301C)
    var shadow: CGFloat

    static func of(_ scheme: ColorScheme) -> QRPalette { scheme == .dark ? .dark : .light }

    static let light = QRPalette(
        ground: [UIColor(rgb: 0xFFFFFF)],
        groundSide: UIColor(rgb: 0xE2E2E2),
        groundShade: UIColor(rgb: 0xCACACA),
        ink: [UIColor(rgb: 0x171717), UIColor(rgb: 0x202020)],
        inkSide: UIColor(rgb: 0x2E2E2E),
        inkShade: UIColor(rgb: 0x0B0B0B),
        finder: UIColor(rgb: 0x171717),
        leaves: [UIColor(rgb: 0x4FB866), UIColor(rgb: 0x45A85B), UIColor(rgb: 0x3C9A51)],
        blossom: [UIColor(rgb: 0xE8F7EB), UIColor(rgb: 0xDCF2E0)],
        shadow: 0.16
    )

    static let dark = QRPalette(
        ground: [UIColor(rgb: 0x262626)],
        groundSide: UIColor(rgb: 0x333333),
        groundShade: UIColor(rgb: 0x2B2B2B),
        ink: [UIColor(rgb: 0xFAFBFA), UIColor(rgb: 0xEDEDED)],
        inkSide: UIColor(rgb: 0xBDBDBD),
        inkShade: UIColor(rgb: 0x8E8E8E),
        finder: UIColor(rgb: 0xFAFBFA),
        leaves: [UIColor(rgb: 0x64D27B), UIColor(rgb: 0x5CC873)],
        blossom: [UIColor(rgb: 0x0C2414), UIColor(rgb: 0x143520)],
        shadow: 0.5
    )
}

private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}

/// Boxes as one geometry, the faces grouped by colour into one element
/// each, lit by their colours alone: the tops their own, the sides the
/// shades the camera's corner sees, as a voxel drawing is shaded.
private struct VoxelMesh {
    struct Colours {
        var top: UIColor
        /// The side facing the camera's left, and the one facing its right.
        var left: UIColor
        var right: UIColor
    }

    private var positions: [SCNVector3] = []
    private var groups: [UIColor: [UInt32]] = [:]

    /// A box one module square from `bottom` to `top`, its bottom face left
    /// out, which nothing ever sees.
    mutating func box(x: Float, z: Float, bottom: Float, top: Float, colours: Colours) {
        let x1 = x + 1, z1 = z + 1
        // Top.
        quad([.init(x, top, z), .init(x, top, z1), .init(x1, top, z1), .init(x1, top, z)], colour: colours.top)
        // The camera sits off the -x, +z corner: -x is its left face, +z
        // its right. The other two only show mid-swing, if at all.
        quad([.init(x, bottom, z), .init(x, bottom, z1), .init(x, top, z1), .init(x, top, z)], colour: colours.left)
        quad([.init(x, bottom, z1), .init(x1, bottom, z1), .init(x1, top, z1), .init(x, top, z1)], colour: colours.right)
        quad([.init(x1, bottom, z1), .init(x1, bottom, z), .init(x1, top, z), .init(x1, top, z1)], colour: colours.right)
        quad([.init(x1, bottom, z), .init(x, bottom, z), .init(x, top, z), .init(x1, top, z)], colour: colours.left)
    }

    /// Four corners counterclockwise seen from outside.
    private mutating func quad(_ corners: [SCNVector3], colour: UIColor) {
        let start = UInt32(positions.count)
        positions.append(contentsOf: corners)
        groups[colour, default: []].append(contentsOf: [start, start + 1, start + 2, start, start + 2, start + 3])
    }

    func geometry() -> SCNGeometry {
        let ordered = groups.sorted { $0.value.count > $1.value.count }
        let elements = ordered.map { SCNGeometryElement(indices: $0.value, primitiveType: .triangles) }
        let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: positions)], elements: elements)
        geometry.materials = ordered.map { colour, _ in
            let material = SCNMaterial()
            material.diffuse.contents = colour
            material.lightingModel = .constant
            material.isDoubleSided = false
            return material
        }
        return geometry
    }
}

/// A QR code's modules, read from Core Image's generator: a square of dark
/// and light, without the quiet zone round it. The tree and the shared
/// image both draw from it.
struct QRModules {
    let count: Int
    private let dark: [Bool]
    /// Kept: making one takes longer than the code does, and the code is
    /// made again at every digit.
    private static let context = CIContext()

    /// `correction` is the generator's level: Q, a quarter of the code to
    /// spare, gives the tree's crown room to blur an edge here and there;
    /// H, the shared image's, room for the mark over its middle.
    init?(text: String, correction: String = "Q") {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = correction
        guard let output = filter.outputImage,
              let image = Self.context.createCGImage(output, from: output.extent) else { return nil }
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 255, count: width * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .none
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        // The generator leaves a margin; keep only the code.
        var rows: [Int] = [], columns: [Int] = []
        for row in 0..<height {
            for column in 0..<width where pixels[row * width + column] < 128 {
                rows.append(row)
                columns.append(column)
            }
        }
        guard let top = rows.min(), let bottom = rows.max(), let left = columns.min(), let right = columns.max() else { return nil }
        let count = min(bottom - top, right - left) + 1
        var dark = [Bool](repeating: false, count: count * count)
        for row in 0..<count {
            for column in 0..<count {
                dark[row * count + column] = pixels[(top + row) * width + left + column] < 128
            }
        }
        self.count = count
        self.dark = dark
    }

    func isDark(row: Int, column: Int) -> Bool {
        dark[row * count + column]
    }

    /// One of the three big squares in the corners, with the light ring
    /// round each.
    func isFinder(row: Int, column: Int) -> Bool {
        let near = 0..<8, far = (count - 8)..<count
        return (near.contains(row) && near.contains(column))
            || (near.contains(row) && far.contains(column))
            || (far.contains(row) && near.contains(column))
    }

    /// The same small number for a module every time, so the tree, and the
    /// shades of the code, look the same on every launch.
    static func noise(row: Int, column: Int) -> Int {
        var value = UInt32(truncatingIfNeeded: row &* 73_856_093 ^ column &* 19_349_663)
        value ^= value >> 13
        value = value &* 0x5BD1_E995
        value ^= value >> 15
        return Int(value % 1024)
    }
}
