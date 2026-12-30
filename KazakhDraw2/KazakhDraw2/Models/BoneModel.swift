import Foundation

public enum PrimitiveKind: String, Codable, CaseIterable, Identifiable {
    case line = "line"
    case capsule = "capsule"
    case circle = "circle"
    case rect = "rect"
    case polygon = "polygon"
    case spritePNG = "spritePNG"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .line: return "Линия"
        case .capsule: return "Капсула"
        case .circle: return "Круг/Овал"
        case .rect: return "Прямоугольник"
        case .polygon: return "Многоугольник"
        case .spritePNG: return "PNG-спрайт"
        }
    }
}

/// A vector primitive or imported PNG sprite attached to a bone in bone-local coordinates.
public struct PrimitiveShape: Codable, Equatable, Identifiable {
    public var id: UUID
    public var kind: PrimitiveKind
    /// Points in bone-local space (used by line/polygon; circle/rect use start/end or center+size).
    public var start: Vec2
    public var end: Vec2
    public var size: Vec2
    public var points: [Vec2]
    public var fillColor: CodableColor
    public var strokeColor: CodableColor
    public var strokeWidth: Double
    public var hasFill: Bool
    public var hasStroke: Bool
    public var cornerRadius: Double
    /// Filename stored in app's Media directory when kind == .spritePNG.
    public var imageFileName: String?
    public var localOpacity: Double

    public init(
        id: UUID = UUID(),
        kind: PrimitiveKind,
        start: Vec2 = .zero,
        end: Vec2 = Vec2(0, 40),
        size: Vec2 = Vec2(30, 30),
        points: [Vec2] = [],
        fillColor: CodableColor = .black,
        strokeColor: CodableColor = .black,
        strokeWidth: Double = 8,
        hasFill: Bool = true,
        hasStroke: Bool = false,
        cornerRadius: Double = 6,
        imageFileName: String? = nil,
        localOpacity: Double = 1.0
    ) {
        self.id = id
        self.kind = kind
        self.start = start
        self.end = end
        self.size = size
        self.points = points
        self.fillColor = fillColor
        self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth
        self.hasFill = hasFill
        self.hasStroke = hasStroke
        self.cornerRadius = cornerRadius
        self.imageFileName = imageFileName
        self.localOpacity = localOpacity
    }
}

/// Definition of a single bone inside a rig/item hierarchy.
public struct BoneDefinition: Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    /// Nil for the root bone of an item.
    public var parentID: UUID?
    /// Base length of the bone vector along local +Y (used for visual guides, IK, and joint placement).
    public var length: Double
    /// Offset from parent's pivot (usually (0, parent.length) for chained bones, or custom anchor for torso/arms).
    public var restOffset: Vec2
    /// Default local rotation in radians.
    public var restAngle: Double
    /// If true, this bone can be driven by a 2-bone analytical IK solver when dragged.
    public var supportsIK: Bool
    /// Bend direction sign (+1 or -1) for 2-bone IK knee/elbow.
    public var ikBendSign: Double
    /// Visual primitives attached to this bone.
    public var shapes: [PrimitiveShape]
    /// Relative draw order inside the item (higher = in front).
    public var zOrder: Int
    /// Custom node tint (optional).
    public var isRoot: Bool { parentID == nil }

    public init(
        id: UUID = UUID(),
        name: String,
        parentID: UUID? = nil,
        length: Double = 45,
        restOffset: Vec2 = .zero,
        restAngle: Double = 0,
        supportsIK: Bool = false,
        ikBendSign: Double = 1.0,
        shapes: [PrimitiveShape] = [],
        zOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.parentID = parentID
        self.length = length
        self.restOffset = restOffset
        self.restAngle = restAngle
        self.supportsIK = supportsIK
        self.ikBendSign = ikBendSign
        self.shapes = shapes
        self.zOrder = zOrder
    }
}

/// Per-frame animated transform override for a single bone.
public struct BonePose: Codable, Equatable {
    /// Additional rotation (radians) relative to restAngle.
    public var angle: Double
    /// Additional position offset relative to restOffset (primarily used by root bone or detached stretching).
    public var offset: Vec2
    /// Length/axial scale and width scale for stretching/squashing.
    public var scaleX: Double
    public var scaleY: Double
    /// Opacity multiplier (0...1) for fade-in/out.
    public var opacity: Double
    /// Mirror horizontally on this bone subtree.
    public var flipX: Bool

    public init(
        angle: Double = 0,
        offset: Vec2 = .zero,
        scaleX: Double = 1.0,
        scaleY: Double = 1.0,
        opacity: Double = 1.0,
        flipX: Bool = false
    ) {
        self.angle = angle
        self.offset = offset
        self.scaleX = scaleX
        self.scaleY = scaleY
        self.opacity = opacity
        self.flipX = flipX
    }

    public static func lerp(_ a: BonePose, _ b: BonePose, t: Double) -> BonePose {
        // Shortest-angle interpolation
        var delta = (b.angle - a.angle).truncatingRemainder(dividingBy: 2 * .pi)
        if delta > .pi { delta -= 2 * .pi }
        if delta < -.pi { delta += 2 * .pi }
        return BonePose(
            angle: a.angle + delta * t,
            offset: Vec2.lerp(a.offset, b.offset, t: t),
            scaleX: a.scaleX + (b.scaleX - a.scaleX) * t,
            scaleY: a.scaleY + (b.scaleY - a.scaleY) * t,
            opacity: a.opacity + (b.opacity - a.opacity) * t,
            flipX: t < 0.5 ? a.flipX : b.flipX
        )
    }
}

public enum SceneItemCategory: String, Codable, CaseIterable, Identifiable {
    case character = "character"
    case prop = "prop"
    case sprite = "sprite"
    case custom = "custom"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .character: return "Персонажи"
        case .prop: return "Предметы"
        case .sprite: return "Спрайты"
        case .custom: return "Мои"
        }
    }
}

/// Optional attachment linking this item's root bone to another item's specific bone.
public struct BoneAttachment: Codable, Equatable {
    public var targetItemID: UUID
    public var targetBoneID: UUID
    public var localOffset: Vec2

    public init(targetItemID: UUID, targetBoneID: UUID, localOffset: Vec2 = .zero) {
        self.targetItemID = targetItemID
        self.targetBoneID = targetBoneID
        self.localOffset = localOffset
    }
}

/// An instance of a rigged character/prop placed in a scene.
public struct SceneItem: Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var category: SceneItemCategory
    public var bones: [BoneDefinition]
    /// Scene draw order (higher = in front).
    public var zIndex: Int
    /// Optional attachment to another item's bone (e.g., sword held in hand bone).
    public var attachment: BoneAttachment?
    /// Whether this item is visible.
    public var isVisible: Bool
    /// Whether IK is enabled when dragging limb ends on this item.
    public var ikEnabled: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        category: SceneItemCategory = .character,
        bones: [BoneDefinition],
        zIndex: Int = 0,
        attachment: BoneAttachment? = nil,
        isVisible: Bool = true,
        ikEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.bones = bones
        self.zIndex = zIndex
        self.attachment = attachment
        self.isVisible = isVisible
        self.ikEnabled = ikEnabled
    }

    public var rootBone: BoneDefinition? {
        bones.first(where: { $0.parentID == nil }) ?? bones.first
    }

    public func bone(id: UUID) -> BoneDefinition? {
        bones.first(where: { $0.id == id })
    }
}
