import Foundation

public enum BackgroundMode: String, Codable, CaseIterable, Identifiable {
    case solid = "solid"
    case gradient = "gradient"
    case image = "image"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .solid: return "Цвет"
        case .gradient: return "Градиент"
        case .image: return "Фото"
        }
    }
}

public struct SceneBackground: Codable, Equatable {
    public var mode: BackgroundMode = .solid
    public var solidColor: CodableColor = CodableColor(hex: "#FFFFFF")
    public var gradientStart: CodableColor = CodableColor(hex: "#7DD3FC")
    public var gradientEnd: CodableColor = CodableColor(hex: "#FEF3C7")
    public var gradientAngleDegrees: Double = 90
    /// Stored image filename inside the app's Media folder.
    public var imageFileName: String?
    public var imageOpacity: Double = 1.0

    public init() {}
}

public enum CameraEasing: String, Codable, CaseIterable, Identifiable {
    case linear = "linear"
    case easeInOut = "easeInOut"
    case easeIn = "easeIn"
    case easeOut = "easeOut"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .linear: return "Линейное"
        case .easeInOut: return "Плавное"
        case .easeIn: return "Ускорение"
        case .easeOut: return "Замедление"
        }
    }

    public func apply(_ t: Double) -> Double {
        let x = max(0, min(1, t))
        switch self {
        case .linear: return x
        case .easeInOut: return x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2
        case .easeIn: return x * x
        case .easeOut: return 1 - (1 - x) * (1 - x)
        }
    }
}

public struct CameraState: Codable, Equatable {
    public var position: Vec2 = .zero
    public var zoom: Double = 1.0
    public var rotation: Double = 0.0 // radians
    public var shakeIntensity: Double = 0.0
    public var shakeFrequency: Double = 18.0
    public var easing: CameraEasing = .easeInOut

    public init(
        position: Vec2 = .zero,
        zoom: Double = 1.0,
        rotation: Double = 0.0,
        shakeIntensity: Double = 0.0,
        shakeFrequency: Double = 18.0,
        easing: CameraEasing = .easeInOut
    ) {
        self.position = position
        self.zoom = zoom
        self.rotation = rotation
        self.shakeIntensity = shakeIntensity
        self.shakeFrequency = shakeFrequency
        self.easing = easing
    }

    public static func lerp(_ a: CameraState, _ b: CameraState, t: Double) -> CameraState {
        let k = b.easing.apply(t)
        var dRot = (b.rotation - a.rotation).truncatingRemainder(dividingBy: 2 * .pi)
        if dRot > .pi { dRot -= 2 * .pi }
        if dRot < -.pi { dRot += 2 * .pi }
        return CameraState(
            position: Vec2.lerp(a.position, b.position, t: k),
            zoom: a.zoom + (b.zoom - a.zoom) * k,
            rotation: a.rotation + dRot * k,
            shakeIntensity: a.shakeIntensity + (b.shakeIntensity - a.shakeIntensity) * k,
            shakeFrequency: a.shakeFrequency + (b.shakeFrequency - a.shakeFrequency) * k,
            easing: b.easing
        )
    }
}

public enum TextBubbleStyle: String, Codable, CaseIterable, Identifiable {
    case speech = "speech"
    case thought = "thought"
    case shout = "shout"
    case subtitle = "subtitle"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .speech: return "Речь"
        case .thought: return "Мысль"
        case .shout: return "Крик"
        case .subtitle: return "Субтитры"
        }
    }
}

public struct TextBubble: Codable, Equatable, Identifiable {
    public var id: UUID
    public var text: String
    public var style: TextBubbleStyle
    public var position: Vec2
    public var fontSize: Double
    public var textColor: CodableColor
    public var backgroundColor: CodableColor
    public var borderColor: CodableColor
    public var tailDirection: Vec2
    public var rotation: Double
    public var scale: Double
    public var opacity: Double
    public var zIndex: Int

    public init(
        id: UUID = UUID(),
        text: String = "Сәлем!",
        style: TextBubbleStyle = .speech,
        position: Vec2 = Vec2(0, -140),
        fontSize: Double = 24,
        textColor: CodableColor = .black,
        backgroundColor: CodableColor = .white,
        borderColor: CodableColor = .black,
        tailDirection: Vec2 = Vec2(-20, 40),
        rotation: Double = 0,
        scale: Double = 1.0,
        opacity: Double = 1.0,
        zIndex: Int = 100
    ) {
        self.id = id
        self.text = text
        self.style = style
        self.position = position
        self.fontSize = fontSize
        self.textColor = textColor
        self.backgroundColor = backgroundColor
        self.borderColor = borderColor
        self.tailDirection = tailDirection
        self.rotation = rotation
        self.scale = scale
        self.opacity = opacity
        self.zIndex = zIndex
    }

    public static func lerp(_ a: TextBubble, _ b: TextBubble, t: Double) -> TextBubble {
        var out = t < 0.5 ? a : b
        out.position = Vec2.lerp(a.position, b.position, t: t)
        out.rotation = a.rotation + (b.rotation - a.rotation) * t
        out.scale = a.scale + (b.scale - a.scale) * t
        out.opacity = a.opacity + (b.opacity - a.opacity) * t
        return out
    }
}

public struct AudioClip: Codable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    /// Filename inside the app's Audio folder (MP3 / M4A / WAV).
    public var fileName: String
    /// Timeline frame where this clip starts playing.
    public var startFrame: Int
    /// Audio trim offset in seconds.
    public var trimStartSeconds: Double
    /// Original total duration in seconds.
    public var durationSeconds: Double
    public var volume: Double
    public var isMuted: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        fileName: String,
        startFrame: Int = 0,
        trimStartSeconds: Double = 0,
        durationSeconds: Double = 3.0,
        volume: Double = 1.0,
        isMuted: Bool = false
    ) {
        self.id = id
        self.title = title
        self.fileName = fileName
        self.startFrame = startFrame
        self.trimStartSeconds = trimStartSeconds
        self.durationSeconds = durationSeconds
        self.volume = volume
        self.isMuted = isMuted
    }
}

/// One keyframe on the timeline storing poses for all items, bubbles, and camera.
public struct AnimationFrame: Codable, Equatable, Identifiable {
    public var id: UUID
    /// ItemID -> (BoneID -> BonePose)
    public var itemPoses: [UUID: [UUID: BonePose]]
    /// ItemID -> Item-level opacity multiplier
    public var itemOpacities: [UUID: Double]
    /// ItemID -> Item-level flipX
    public var itemFlipX: [UUID: Bool]
    /// Text bubbles present on this frame (keyed by id for interpolation)
    public var textBubbles: [TextBubble]
    /// Camera state on this frame
    public var camera: CameraState
    /// Optional explicit camera keyframe flag
    public var isCameraKeyframe: Bool

    public init(
        id: UUID = UUID(),
        itemPoses: [UUID: [UUID: BonePose]] = [:],
        itemOpacities: [UUID: Double] = [:],
        itemFlipX: [UUID: Bool] = [:],
        textBubbles: [TextBubble] = [],
        camera: CameraState = CameraState(),
        isCameraKeyframe: Bool = false
    ) {
        self.id = id
        self.itemPoses = itemPoses
        self.itemOpacities = itemOpacities
        self.itemFlipX = itemFlipX
        self.textBubbles = textBubbles
        self.camera = camera
        self.isCameraKeyframe = isCameraKeyframe
    }

    public func duplicate() -> AnimationFrame {
        var copy = self
        copy.id = UUID()
        return copy
    }
}

public struct CanvasPreset: Codable, Equatable, Identifiable {
    public var id: String { "\(Int(width))x\(Int(height))" }
    public var label: String
    public var width: Double
    public var height: Double

    public static let all: [CanvasPreset] = [
        CanvasPreset(label: "16:9 HD (1280×720)", width: 1280, height: 720),
        CanvasPreset(label: "16:9 Full HD (1920×1080)", width: 1920, height: 1080),
        CanvasPreset(label: "4:3 Классика (1024×768)", width: 1024, height: 768),
        CanvasPreset(label: "1:1 Квадрат (1080×1080)", width: 1080, height: 1080),
        CanvasPreset(label: "9:16 Reels/Shorts (720×1280)", width: 720, height: 1280)
    ]
}

/// Complete animation project stored in local SQLite database.
public struct CartoonProject: Codable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var createdAt: Date
    public var updatedAt: Date
    public var canvasWidth: Double
    public var canvasHeight: Double
    public var fps: Int
    public var tweenEnabled: Bool
    /// Number of interpolated sub-frames between keyframes during playback/export.
    public var tweenSteps: Int
    public var loopPlayback: Bool
    public var onionSkinEnabled: Bool
    public var onionSkinPrevCount: Int
    public var onionSkinNextCount: Int
    public var background: SceneBackground
    public var items: [SceneItem]
    public var frames: [AnimationFrame]
    public var audioClips: [AudioClip]

    public init(
        id: UUID = UUID(),
        title: String = "Новый мультфильм",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        canvasWidth: Double = 1280,
        canvasHeight: Double = 720,
        fps: Int = 12,
        tweenEnabled: Bool = true,
        tweenSteps: Int = 2,
        loopPlayback: Bool = true,
        onionSkinEnabled: Bool = true,
        onionSkinPrevCount: Int = 1,
        onionSkinNextCount: Int = 1,
        background: SceneBackground = SceneBackground(),
        items: [SceneItem] = [],
        frames: [AnimationFrame] = [AnimationFrame()],
        audioClips: [AudioClip] = []
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.fps = fps
        self.tweenEnabled = tweenEnabled
        self.tweenSteps = tweenSteps
        self.loopPlayback = loopPlayback
        self.onionSkinEnabled = onionSkinEnabled
        self.onionSkinPrevCount = onionSkinPrevCount
        self.onionSkinNextCount = onionSkinNextCount
        self.background = background
        self.items = items
        self.frames = frames.isEmpty ? [AnimationFrame()] : frames
        self.audioClips = audioClips
    }
}
