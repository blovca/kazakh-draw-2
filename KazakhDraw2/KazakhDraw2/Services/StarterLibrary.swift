import Foundation

/// Built-in starter kit of rigged characters, props, and Kazakh-inspired assets.
public enum StarterLibrary {
    public static let allBuiltIn: [LibraryItem] = [
        makeClassicStickman(name: "Стикмен (Классик)", color: .black),
        makeClassicStickman(name: "Стикмен (Синий)", color: .cobalt),
        makeKazakhBatyr(),
        makeCartoonHero(),
        makeRobot(),
        makeSword(),
        makeShield(),
        makeDombyra(),
        makeBall(),
        makeTree(),
        makeYurt()
    ]

    /// Creates a starter demo project so first-time users immediately have an animated Kazakh-themed scene!
    public static func makeDemoProject() -> CartoonProject {
        var bg = SceneBackground()
        bg.mode = .gradient
        bg.gradientStart = CodableColor(hex: "#00AFCA")
        bg.gradientEnd = CodableColor(hex: "#FEF3C7")
        bg.gradientAngleDegrees = 90

        let batyr = makeKazakhBatyr().instantiate(zIndex: 2)
        let yurt = makeYurt().instantiate(zIndex: 0)
        let stickman = makeClassicStickman(name: "Стикмен", color: .black).instantiate(zIndex: 1)

        var frame1 = AnimationFrame()
        if let root = batyr.rootBone {
            frame1.itemPoses[batyr.id] = [root.id: BonePose(offset: Vec2(-130, 80))]
        }
        if let root = yurt.rootBone {
            frame1.itemPoses[yurt.id] = [root.id: BonePose(offset: Vec2(220, 145), scaleX: 1.0, scaleY: 1.0)]
        }
        if let root = stickman.rootBone {
            frame1.itemPoses[stickman.id] = [root.id: BonePose(offset: Vec2(30, 85))]
        }
        frame1.textBubbles = [
            TextBubble(
                text: "Сәлем, Kazakh Draw 2!",
                style: .speech,
                position: Vec2(-10, -170),
                fontSize: 22,
                textColor: .black,
                backgroundColor: .white,
                borderColor: .black
            )
        ]

        // Frame 2 with animated wave pose so pressing Play immediately shows smooth skeletal motion!
        var frame2 = frame1.duplicate()
        if let armBone = batyr.bones.first(where: { $0.name == "Плечо П" }) {
            frame2.itemPoses[batyr.id, default: [:]][armBone.id] = BonePose(angle: -1.1)
        }
        if let forearm = batyr.bones.first(where: { $0.name == "Предплечье П" }) {
            frame2.itemPoses[batyr.id, default: [:]][forearm.id] = BonePose(angle: -0.7)
        }
        if let head = batyr.bones.first(where: { $0.name == "Голова" }) {
            frame2.itemPoses[batyr.id, default: [:]][head.id] = BonePose(angle: 0.12)
        }
        if let armL = stickman.bones.first(where: { $0.name == "Плечо Л" }) {
            frame2.itemPoses[stickman.id, default: [:]][armL.id] = BonePose(angle: 1.2)
        }

        // Frame 3 return wave
        var frame3 = frame1.duplicate()
        if let armBone = batyr.bones.first(where: { $0.name == "Плечо П" }) {
            frame3.itemPoses[batyr.id, default: [:]][armBone.id] = BonePose(angle: -0.55)
        }
        if let forearm = batyr.bones.first(where: { $0.name == "Предплечье П" }) {
            frame3.itemPoses[batyr.id, default: [:]][forearm.id] = BonePose(angle: -0.25)
        }
        if let sRoot = stickman.rootBone {
            frame3.itemPoses[stickman.id, default: [:]][sRoot.id] = BonePose(offset: Vec2(55, 65))
        }

        return CartoonProject(
            title: "Демо-сцена: Приветствие",
            fps: 12,
            tweenEnabled: true,
            tweenSteps: 3,
            loopPlayback: true,
            onionSkinEnabled: true,
            background: bg,
            items: [yurt, stickman, batyr],
            frames: [frame1, frame2, frame3]
        )
    }

    // MARK: - Character Builders

    public static func makeClassicStickman(name: String, color: CodableColor) -> LibraryItem {
        let rootID = UUID()
        let torsoID = UUID()
        let headID = UUID()
        let armL1ID = UUID(), armL2ID = UUID()
        let armR1ID = UUID(), armR2ID = UUID()
        let legL1ID = UUID(), legL2ID = UUID()
        let legR1ID = UUID(), legR2ID = UUID()

        let limbWidth: Double = 14

        let bones: [BoneDefinition] = [
            BoneDefinition(id: rootID, name: "Таз (Root)", parentID: nil, length: 1, restOffset: .zero, zOrder: 1),
            BoneDefinition(
                id: torsoID, name: "Торс", parentID: rootID, length: 82, restOffset: .zero, restAngle: .pi,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 82), strokeColor: color, strokeWidth: 16, hasFill: false, hasStroke: true)],
                zOrder: 2
            ),
            BoneDefinition(
                id: headID, name: "Голова", parentID: torsoID, length: 38, restOffset: Vec2(0, 88), restAngle: 0,
                shapes: [PrimitiveShape(kind: .circle, start: Vec2(0, 22), size: Vec2(46, 46), fillColor: color, strokeColor: .black, strokeWidth: 2, hasFill: true, hasStroke: false)],
                zOrder: 3
            ),
            // Left arm
            BoneDefinition(
                id: armL1ID, name: "Плечо Л", parentID: torsoID, length: 50, restOffset: Vec2(0, 74), restAngle: 2.45,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 50), strokeColor: color, strokeWidth: limbWidth, hasFill: false, hasStroke: true)],
                zOrder: 4
            ),
            BoneDefinition(
                id: armL2ID, name: "Предплечье Л", parentID: armL1ID, length: 46, restOffset: Vec2(0, 50), restAngle: -0.25,
                supportsIK: true, ikBendSign: -1,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 46), strokeColor: color, strokeWidth: limbWidth - 1, hasFill: false, hasStroke: true)],
                zOrder: 4
            ),
            // Right arm
            BoneDefinition(
                id: armR1ID, name: "Плечо П", parentID: torsoID, length: 50, restOffset: Vec2(0, 74), restAngle: -2.45,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 50), strokeColor: color, strokeWidth: limbWidth, hasFill: false, hasStroke: true)],
                zOrder: 0
            ),
            BoneDefinition(
                id: armR2ID, name: "Предплечье П", parentID: armR1ID, length: 46, restOffset: Vec2(0, 50), restAngle: 0.25,
                supportsIK: true, ikBendSign: 1,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 46), strokeColor: color, strokeWidth: limbWidth - 1, hasFill: false, hasStroke: true)],
                zOrder: 0
            ),
            // Left leg
            BoneDefinition(
                id: legL1ID, name: "Бедро Л", parentID: rootID, length: 58, restOffset: .zero, restAngle: 0.32,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 58), strokeColor: color, strokeWidth: limbWidth, hasFill: false, hasStroke: true)],
                zOrder: 1
            ),
            BoneDefinition(
                id: legL2ID, name: "Голень Л", parentID: legL1ID, length: 56, restOffset: Vec2(0, 58), restAngle: -0.1,
                supportsIK: true, ikBendSign: -1,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 56), strokeColor: color, strokeWidth: limbWidth - 1, hasFill: false, hasStroke: true)],
                zOrder: 1
            ),
            // Right leg
            BoneDefinition(
                id: legR1ID, name: "Бедро П", parentID: rootID, length: 58, restOffset: .zero, restAngle: -0.32,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 58), strokeColor: color, strokeWidth: limbWidth, hasFill: false, hasStroke: true)],
                zOrder: 0
            ),
            BoneDefinition(
                id: legR2ID, name: "Голень П", parentID: legR1ID, length: 56, restOffset: Vec2(0, 58), restAngle: 0.1,
                supportsIK: true, ikBendSign: 1,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 56), strokeColor: color, strokeWidth: limbWidth - 1, hasFill: false, hasStroke: true)],
                zOrder: 0
            )
        ]

        return LibraryItem(name: name, category: .character, description: "Классический шарнирный стикмен с IK", isBuiltIn: true, bones: bones)
    }

    public static func makeKazakhBatyr() -> LibraryItem {
        let rootID = UUID(), torsoID = UUID(), headID = UUID()
        let armL1ID = UUID(), armL2ID = UUID(), armR1ID = UUID(), armR2ID = UUID()
        let legL1ID = UUID(), legL2ID = UUID(), legR1ID = UUID(), legR2ID = UUID()
        let cloakID = UUID()

        let outline = CodableColor(hex: "#1E293B")
        let sky = CodableColor(hex: "#0097B2")
        let gold = CodableColor(hex: "#FEC50C")
        let skin = CodableColor(hex: "#F4C29F")
        let leather = CodableColor(hex: "#5D4037")

        let bones: [BoneDefinition] = [
            BoneDefinition(id: rootID, name: "Таз (Root)", parentID: nil, length: 1, zOrder: 2),
            BoneDefinition(
                id: cloakID, name: "Плащ", parentID: torsoID, length: 95, restOffset: Vec2(-6, 76), restAngle: 2.85,
                shapes: [
                    PrimitiveShape(
                        kind: .polygon,
                        points: [Vec2(-12, 0), Vec2(16, 0), Vec2(32, 95), Vec2(-26, 90)],
                        fillColor: CodableColor(hex: "#D62828"), strokeColor: outline, strokeWidth: 3, hasFill: true, hasStroke: true
                    )
                ],
                zOrder: -2
            ),
            BoneDefinition(
                id: torsoID, name: "Торс", parentID: rootID, length: 82, restOffset: .zero, restAngle: .pi,
                shapes: [
                    PrimitiveShape(kind: .rect, start: Vec2(0, 42), size: Vec2(50, 78), fillColor: sky, strokeColor: outline, strokeWidth: 3.5, hasFill: true, hasStroke: true, cornerRadius: 12),
                    PrimitiveShape(kind: .rect, start: Vec2(0, 14), size: Vec2(52, 14), fillColor: gold, strokeColor: outline, strokeWidth: 2.5, hasFill: true, hasStroke: true, cornerRadius: 4)
                ],
                zOrder: 2
            ),
            BoneDefinition(
                id: headID, name: "Голова", parentID: torsoID, length: 42, restOffset: Vec2(0, 88), restAngle: 0,
                shapes: [
                    PrimitiveShape(kind: .circle, start: Vec2(0, 22), size: Vec2(48, 48), fillColor: skin, strokeColor: outline, strokeWidth: 3.2, hasFill: true, hasStroke: true),
                    // Stylized traditional helmet/cap
                    PrimitiveShape(
                        kind: .polygon,
                        points: [Vec2(-26, 28), Vec2(26, 28), Vec2(18, 52), Vec2(0, 68), Vec2(-18, 52)],
                        fillColor: sky, strokeColor: outline, strokeWidth: 3, hasFill: true, hasStroke: true
                    ),
                    PrimitiveShape(kind: .rect, start: Vec2(0, 31), size: Vec2(54, 10), fillColor: gold, strokeColor: outline, strokeWidth: 2.5, hasFill: true, hasStroke: true, cornerRadius: 5),
                    PrimitiveShape(kind: .circle, start: Vec2(-9, 18), size: Vec2(6, 6), fillColor: outline, hasFill: true),
                    PrimitiveShape(kind: .circle, start: Vec2(9, 18), size: Vec2(6, 6), fillColor: outline, hasFill: true)
                ],
                zOrder: 4
            ),
            BoneDefinition(
                id: armL1ID, name: "Плечо Л", parentID: torsoID, length: 48, restOffset: Vec2(-24, 72), restAngle: 2.65,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 48), strokeColor: sky, strokeWidth: 16, hasFill: false, hasStroke: true)],
                zOrder: 5
            ),
            BoneDefinition(
                id: armL2ID, name: "Предплечье Л", parentID: armL1ID, length: 42, restOffset: Vec2(0, 48), restAngle: -0.25,
                supportsIK: true, ikBendSign: -1,
                shapes: [
                    PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 42), strokeColor: leather, strokeWidth: 14, hasFill: false, hasStroke: true),
                    PrimitiveShape(kind: .circle, start: Vec2(0, 44), size: Vec2(15, 15), fillColor: skin, strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true)
                ],
                zOrder: 5
            ),
            BoneDefinition(
                id: armR1ID, name: "Плечо П", parentID: torsoID, length: 48, restOffset: Vec2(24, 72), restAngle: -2.55,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 48), strokeColor: sky, strokeWidth: 16, hasFill: false, hasStroke: true)],
                zOrder: 0
            ),
            BoneDefinition(
                id: armR2ID, name: "Предплечье П", parentID: armR1ID, length: 42, restOffset: Vec2(0, 48), restAngle: 0.25,
                supportsIK: true, ikBendSign: 1,
                shapes: [
                    PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 42), strokeColor: leather, strokeWidth: 14, hasFill: false, hasStroke: true),
                    PrimitiveShape(kind: .circle, start: Vec2(0, 44), size: Vec2(15, 15), fillColor: skin, strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true)
                ],
                zOrder: 0
            ),
            BoneDefinition(
                id: legL1ID, name: "Бедро Л", parentID: rootID, length: 54, restOffset: Vec2(-13, 0), restAngle: 0.18,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 54), strokeColor: CodableColor(hex: "#264653"), strokeWidth: 18, hasFill: false, hasStroke: true)],
                zOrder: 1
            ),
            BoneDefinition(
                id: legL2ID, name: "Голень Л", parentID: legL1ID, length: 52, restOffset: Vec2(0, 54), restAngle: -0.08,
                supportsIK: true, ikBendSign: -1,
                shapes: [
                    PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 52), strokeColor: leather, strokeWidth: 16, hasFill: false, hasStroke: true),
                    PrimitiveShape(kind: .rect, start: Vec2(8, 52), size: Vec2(28, 12), fillColor: leather, strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true, cornerRadius: 6)
                ],
                zOrder: 1
            ),
            BoneDefinition(
                id: legR1ID, name: "Бедро П", parentID: rootID, length: 54, restOffset: Vec2(13, 0), restAngle: -0.18,
                shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 54), strokeColor: CodableColor(hex: "#264653"), strokeWidth: 18, hasFill: false, hasStroke: true)],
                zOrder: 0
            ),
            BoneDefinition(
                id: legR2ID, name: "Голень П", parentID: legR1ID, length: 52, restOffset: Vec2(0, 54), restAngle: 0.08,
                supportsIK: true, ikBendSign: 1,
                shapes: [
                    PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 52), strokeColor: leather, strokeWidth: 16, hasFill: false, hasStroke: true),
                    PrimitiveShape(kind: .rect, start: Vec2(8, 52), size: Vec2(28, 12), fillColor: leather, strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true, cornerRadius: 6)
                ],
                zOrder: 0
            )
        ]

        return LibraryItem(name: "Батыр (Казахский герой)", category: .character, description: "Стилизованный персонаж в небесно-золотом костюме с плащом", isBuiltIn: true, bones: bones)
    }

    public static func makeCartoonHero() -> LibraryItem {
        let rootID = UUID(), torsoID = UUID(), headID = UUID()
        let armL1ID = UUID(), armL2ID = UUID(), armR1ID = UUID(), armR2ID = UUID()
        let legL1ID = UUID(), legL2ID = UUID(), legR1ID = UUID(), legR2ID = UUID()
        let outline = CodableColor(hex: "#1A1A2E")
        let hoodie = CodableColor(hex: "#FF6B6B")
        let pants = CodableColor(hex: "#3D5A80")
        let skin = CodableColor(hex: "#FFE0BD")

        let bones: [BoneDefinition] = [
            BoneDefinition(id: rootID, name: "Таз (Root)", parentID: nil, length: 1, zOrder: 1),
            BoneDefinition(
                id: torsoID, name: "Торс", parentID: rootID, length: 78, restAngle: .pi,
                shapes: [PrimitiveShape(kind: .rect, start: Vec2(0, 39), size: Vec2(46, 74), fillColor: hoodie, strokeColor: outline, strokeWidth: 3.5, hasFill: true, hasStroke: true, cornerRadius: 14)],
                zOrder: 2
            ),
            BoneDefinition(
                id: headID, name: "Голова", parentID: torsoID, length: 40, restOffset: Vec2(0, 82),
                shapes: [
                    PrimitiveShape(kind: .circle, start: Vec2(0, 24), size: Vec2(52, 52), fillColor: skin, strokeColor: outline, strokeWidth: 3.5, hasFill: true, hasStroke: true),
                    PrimitiveShape(kind: .circle, start: Vec2(-10, 22), size: Vec2(8, 10), fillColor: outline, hasFill: true),
                    PrimitiveShape(kind: .circle, start: Vec2(10, 22), size: Vec2(8, 10), fillColor: outline, hasFill: true),
                    PrimitiveShape(kind: .rect, start: Vec2(0, 48), size: Vec2(44, 14), fillColor: CodableColor(hex: "#2B2D42"), strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true, cornerRadius: 6)
                ],
                zOrder: 4
            ),
            BoneDefinition(id: armL1ID, name: "Плечо Л", parentID: torsoID, length: 44, restOffset: Vec2(-22, 68), restAngle: 2.55,
                           shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 44), strokeColor: hoodie, strokeWidth: 16, hasFill: false, hasStroke: true)], zOrder: 5),
            BoneDefinition(id: armL2ID, name: "Предплечье Л", parentID: armL1ID, length: 38, restOffset: Vec2(0, 44), restAngle: -0.2, supportsIK: true, ikBendSign: -1,
                           shapes: [
                            PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 38), strokeColor: skin, strokeWidth: 12, hasFill: false, hasStroke: true),
                            PrimitiveShape(kind: .circle, start: Vec2(0, 40), size: Vec2(14, 14), fillColor: skin, strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true)
                           ], zOrder: 5),
            BoneDefinition(id: armR1ID, name: "Плечо П", parentID: torsoID, length: 44, restOffset: Vec2(22, 68), restAngle: -2.55,
                           shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 44), strokeColor: hoodie, strokeWidth: 16, hasFill: false, hasStroke: true)], zOrder: 0),
            BoneDefinition(id: armR2ID, name: "Предплечье П", parentID: armR1ID, length: 38, restOffset: Vec2(0, 44), restAngle: 0.2, supportsIK: true, ikBendSign: 1,
                           shapes: [
                            PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 38), strokeColor: skin, strokeWidth: 12, hasFill: false, hasStroke: true),
                            PrimitiveShape(kind: .circle, start: Vec2(0, 40), size: Vec2(14, 14), fillColor: skin, strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true)
                           ], zOrder: 0),
            BoneDefinition(id: legL1ID, name: "Бедро Л", parentID: rootID, length: 50, restOffset: Vec2(-12, 0), restAngle: 0.16,
                           shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 50), strokeColor: pants, strokeWidth: 18, hasFill: false, hasStroke: true)], zOrder: 1),
            BoneDefinition(id: legL2ID, name: "Голень Л", parentID: legL1ID, length: 48, restOffset: Vec2(0, 50), restAngle: -0.05, supportsIK: true, ikBendSign: -1,
                           shapes: [
                            PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 48), strokeColor: pants, strokeWidth: 16, hasFill: false, hasStroke: true),
                            PrimitiveShape(kind: .rect, start: Vec2(8, 48), size: Vec2(26, 12), fillColor: .white, strokeColor: outline, strokeWidth: 2.5, hasFill: true, hasStroke: true, cornerRadius: 5)
                           ], zOrder: 1),
            BoneDefinition(id: legR1ID, name: "Бедро П", parentID: rootID, length: 50, restOffset: Vec2(12, 0), restAngle: -0.16,
                           shapes: [PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 50), strokeColor: pants, strokeWidth: 18, hasFill: false, hasStroke: true)], zOrder: 0),
            BoneDefinition(id: legR2ID, name: "Голень П", parentID: legR1ID, length: 48, restOffset: Vec2(0, 50), restAngle: 0.05, supportsIK: true, ikBendSign: 1,
                           shapes: [
                            PrimitiveShape(kind: .line, start: .zero, end: Vec2(0, 48), strokeColor: pants, strokeWidth: 16, hasFill: false, hasStroke: true),
                            PrimitiveShape(kind: .rect, start: Vec2(8, 48), size: Vec2(26, 12), fillColor: .white, strokeColor: outline, strokeWidth: 2.5, hasFill: true, hasStroke: true, cornerRadius: 5)
                           ], zOrder: 0)
        ]

        return LibraryItem(name: "Аниматор (Мультяшка)", category: .character, description: "Яркий мультяшный персонаж в худи", isBuiltIn: true, bones: bones)
    }

    public static func makeRobot() -> LibraryItem {
        let rootID = UUID(), torsoID = UUID(), headID = UUID()
        let armL1ID = UUID(), armL2ID = UUID(), armR1ID = UUID(), armR2ID = UUID()
        let legL1ID = UUID(), legL2ID = UUID(), legR1ID = UUID(), legR2ID = UUID()
        let metal = CodableColor(hex: "#94A3B8")
        let darkMetal = CodableColor(hex: "#334155")
        let visor = CodableColor(hex: "#22D3EE")

        let bones: [BoneDefinition] = [
            BoneDefinition(id: rootID, name: "Таз (Root)", parentID: nil, length: 1, zOrder: 1),
            BoneDefinition(
                id: torsoID, name: "Корпус", parentID: rootID, length: 84, restAngle: .pi,
                shapes: [
                    PrimitiveShape(kind: .rect, start: Vec2(0, 42), size: Vec2(64, 78), fillColor: metal, strokeColor: darkMetal, strokeWidth: 4, hasFill: true, hasStroke: true, cornerRadius: 10),
                    PrimitiveShape(kind: .circle, start: Vec2(0, 48), size: Vec2(22, 22), fillColor: visor, strokeColor: darkMetal, strokeWidth: 3, hasFill: true, hasStroke: true)
                ],
                zOrder: 2
            ),
            BoneDefinition(
                id: headID, name: "Голова", parentID: torsoID, length: 42, restOffset: Vec2(0, 88),
                shapes: [
                    PrimitiveShape(kind: .rect, start: Vec2(0, 24), size: Vec2(52, 42), fillColor: metal, strokeColor: darkMetal, strokeWidth: 4, hasFill: true, hasStroke: true, cornerRadius: 8),
                    PrimitiveShape(kind: .rect, start: Vec2(0, 24), size: Vec2(36, 12), fillColor: visor, hasFill: true, cornerRadius: 4),
                    PrimitiveShape(kind: .line, start: Vec2(0, 46), end: Vec2(0, 62), strokeColor: darkMetal, strokeWidth: 4, hasFill: false, hasStroke: true),
                    PrimitiveShape(kind: .circle, start: Vec2(0, 64), size: Vec2(10, 10), fillColor: .kazakhGold, hasFill: true)
                ],
                zOrder: 4
            ),
            BoneDefinition(id: armL1ID, name: "Плечо Л", parentID: torsoID, length: 46, restOffset: Vec2(-34, 70), restAngle: 2.7,
                           shapes: [PrimitiveShape(kind: .rect, start: Vec2(0, 23), size: Vec2(16, 46), fillColor: darkMetal, hasFill: true, cornerRadius: 4)], zOrder: 5),
            BoneDefinition(id: armL2ID, name: "Предплечье Л", parentID: armL1ID, length: 44, restOffset: Vec2(0, 46), restAngle: -0.2, supportsIK: true, ikBendSign: -1,
                           shapes: [PrimitiveShape(kind: .rect, start: Vec2(0, 22), size: Vec2(14, 44), fillColor: metal, strokeColor: darkMetal, strokeWidth: 2, hasFill: true, hasStroke: true, cornerRadius: 4)], zOrder: 5),
            BoneDefinition(id: armR1ID, name: "Плечо П", parentID: torsoID, length: 46, restOffset: Vec2(34, 70), restAngle: -2.7,
                           shapes: [PrimitiveShape(kind: .rect, start: Vec2(0, 23), size: Vec2(16, 46), fillColor: darkMetal, hasFill: true, cornerRadius: 4)], zOrder: 0),
            BoneDefinition(id: armR2ID, name: "Предплечье П", parentID: armR1ID, length: 44, restOffset: Vec2(0, 46), restAngle: 0.2, supportsIK: true, ikBendSign: 1,
                           shapes: [PrimitiveShape(kind: .rect, start: Vec2(0, 22), size: Vec2(14, 44), fillColor: metal, strokeColor: darkMetal, strokeWidth: 2, hasFill: true, hasStroke: true, cornerRadius: 4)], zOrder: 0),
            BoneDefinition(id: legL1ID, name: "Бедро Л", parentID: rootID, length: 50, restOffset: Vec2(-18, 0), restAngle: 0.1,
                           shapes: [PrimitiveShape(kind: .rect, start: Vec2(0, 25), size: Vec2(18, 50), fillColor: darkMetal, hasFill: true, cornerRadius: 4)], zOrder: 1),
            BoneDefinition(id: legL2ID, name: "Голень Л", parentID: legL1ID, length: 50, restOffset: Vec2(0, 50), restAngle: 0, supportsIK: true, ikBendSign: -1,
                           shapes: [PrimitiveShape(kind: .rect, start: Vec2(0, 25), size: Vec2(20, 50), fillColor: metal, strokeColor: darkMetal, strokeWidth: 2.5, hasFill: true, hasStroke: true, cornerRadius: 4)], zOrder: 1),
            BoneDefinition(id: legR1ID, name: "Бедро П", parentID: rootID, length: 50, restOffset: Vec2(18, 0), restAngle: -0.1,
                           shapes: [PrimitiveShape(kind: .rect, start: Vec2(0, 25), size: Vec2(18, 50), fillColor: darkMetal, hasFill: true, cornerRadius: 4)], zOrder: 0),
            BoneDefinition(id: legR2ID, name: "Голень П", parentID: legR1ID, length: 50, restOffset: Vec2(0, 50), restAngle: 0, supportsIK: true, ikBendSign: 1,
                           shapes: [PrimitiveShape(kind: .rect, start: Vec2(0, 25), size: Vec2(20, 50), fillColor: metal, strokeColor: darkMetal, strokeWidth: 2.5, hasFill: true, hasStroke: true, cornerRadius: 4)], zOrder: 0)
        ]

        return LibraryItem(name: "Робот", category: .character, description: "Механический персонаж для экшн-сцен", isBuiltIn: true, bones: bones)
    }

    // MARK: - Props

    public static func makeSword() -> LibraryItem {
        let rootID = UUID()
        let outline = CodableColor(hex: "#1E293B")
        let bones = [
            BoneDefinition(
                id: rootID, name: "Рукоять", parentID: nil, length: 120,
                shapes: [
                    PrimitiveShape(kind: .rect, start: Vec2(0, -10), size: Vec2(10, 32), fillColor: CodableColor(hex: "#6D4C41"), strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true, cornerRadius: 4),
                    PrimitiveShape(kind: .rect, start: Vec2(0, 8), size: Vec2(42, 10), fillColor: .kazakhGold, strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true, cornerRadius: 4),
                    PrimitiveShape(
                        kind: .polygon,
                        points: [Vec2(-8, 12), Vec2(8, 12), Vec2(6, 98), Vec2(0, 124), Vec2(-6, 98)],
                        fillColor: CodableColor(hex: "#E2E8F0"), strokeColor: outline, strokeWidth: 2.5, hasFill: true, hasStroke: true
                    )
                ]
            )
        ]
        return LibraryItem(name: "Меч (Қылыш)", category: .prop, description: "Оружие — можно привязать к кости руки", isBuiltIn: true, bones: bones)
    }

    public static func makeShield() -> LibraryItem {
        let rootID = UUID()
        let outline = CodableColor(hex: "#1E293B")
        let bones = [
            BoneDefinition(
                id: rootID, name: "Щит", parentID: nil, length: 60,
                shapes: [
                    PrimitiveShape(kind: .circle, start: .zero, size: Vec2(78, 78), fillColor: .kazakhSky, strokeColor: outline, strokeWidth: 4, hasFill: true, hasStroke: true),
                    PrimitiveShape(kind: .circle, start: .zero, size: Vec2(58, 58), fillColor: .kazakhSky, strokeColor: .kazakhGold, strokeWidth: 5, hasFill: false, hasStroke: true),
                    PrimitiveShape(kind: .circle, start: .zero, size: Vec2(20, 20), fillColor: .kazakhGold, strokeColor: outline, strokeWidth: 2.5, hasFill: true, hasStroke: true)
                ]
            )
        ]
        return LibraryItem(name: "Щит (Қалқан)", category: .prop, description: "Круглый щит с золотым орнаментом", isBuiltIn: true, bones: bones)
    }

    public static func makeDombyra() -> LibraryItem {
        let rootID = UUID()
        let wood = CodableColor(hex: "#C68642")
        let darkWood = CodableColor(hex: "#5C3A21")
        let bones = [
            BoneDefinition(
                id: rootID, name: "Домбыра", parentID: nil, length: 115,
                shapes: [
                    PrimitiveShape(kind: .circle, start: Vec2(0, 12), size: Vec2(46, 56), fillColor: wood, strokeColor: darkWood, strokeWidth: 3.5, hasFill: true, hasStroke: true),
                    PrimitiveShape(kind: .rect, start: Vec2(0, 74), size: Vec2(9, 86), fillColor: wood, strokeColor: darkWood, strokeWidth: 2.5, hasFill: true, hasStroke: true, cornerRadius: 3),
                    PrimitiveShape(kind: .circle, start: Vec2(0, 16), size: Vec2(8, 8), fillColor: darkWood, hasFill: true),
                    PrimitiveShape(kind: .line, start: Vec2(-2, -6), end: Vec2(-2, 114), strokeColor: CodableColor(hex: "#F8FAFC"), strokeWidth: 1.5, hasFill: false, hasStroke: true),
                    PrimitiveShape(kind: .line, start: Vec2(2, -6), end: Vec2(2, 114), strokeColor: CodableColor(hex: "#F8FAFC"), strokeWidth: 1.5, hasFill: false, hasStroke: true)
                ]
            )
        ]
        return LibraryItem(name: "Домбыра", category: .prop, description: "Национальный инструмент", isBuiltIn: true, bones: bones)
    }

    public static func makeBall() -> LibraryItem {
        let rootID = UUID()
        let bones = [
            BoneDefinition(
                id: rootID, name: "Мяч", parentID: nil, length: 30,
                shapes: [
                    PrimitiveShape(kind: .circle, start: .zero, size: Vec2(46, 46), fillColor: .coral, strokeColor: .black, strokeWidth: 3, hasFill: true, hasStroke: true),
                    PrimitiveShape(kind: .circle, start: Vec2(-8, -8), size: Vec2(12, 12), fillColor: CodableColor.white.withAlpha(0.6), hasFill: true)
                ]
            )
        ]
        return LibraryItem(name: "Мяч", category: .prop, description: "Простой мяч для физики и тренировок", isBuiltIn: true, bones: bones)
    }

    public static func makeTree() -> LibraryItem {
        let rootID = UUID()
        let crownID = UUID()
        let outline = CodableColor(hex: "#1E293B")
        let bones = [
            BoneDefinition(
                id: rootID, name: "Ствол", parentID: nil, length: 120,
                shapes: [
                    PrimitiveShape(kind: .rect, start: Vec2(0, -60), size: Vec2(28, 130), fillColor: CodableColor(hex: "#8D5524"), strokeColor: outline, strokeWidth: 3, hasFill: true, hasStroke: true, cornerRadius: 8)
                ],
                zOrder: 0
            ),
            BoneDefinition(
                id: crownID, name: "Крона", parentID: rootID, length: 60, restOffset: Vec2(0, -120),
                shapes: [
                    PrimitiveShape(kind: .circle, start: Vec2(0, -20), size: Vec2(130, 110), fillColor: CodableColor(hex: "#2ECC71"), strokeColor: outline, strokeWidth: 3.5, hasFill: true, hasStroke: true),
                    PrimitiveShape(kind: .circle, start: Vec2(-42, -5), size: Vec2(78, 74), fillColor: CodableColor(hex: "#27AE60"), strokeColor: outline, strokeWidth: 2.5, hasFill: true, hasStroke: true),
                    PrimitiveShape(kind: .circle, start: Vec2(42, -5), size: Vec2(78, 74), fillColor: CodableColor(hex: "#27AE60"), strokeColor: outline, strokeWidth: 2.5, hasFill: true, hasStroke: true)
                ],
                zOrder: 1
            )
        ]
        return LibraryItem(name: "Дерево", category: .prop, description: "Дерево с подвижной кроной для ветра", isBuiltIn: true, bones: bones)
    }

    public static func makeYurt() -> LibraryItem {
        let rootID = UUID()
        let outline = CodableColor(hex: "#334155")
        let felt = CodableColor(hex: "#F8FAFC")
        let accent = CodableColor(hex: "#D62828")
        let door = CodableColor(hex: "#9C6644")
        let bones = [
            BoneDefinition(
                id: rootID, name: "Юрта (Киіз үй)", parentID: nil, length: 120,
                shapes: [
                    PrimitiveShape(kind: .rect, start: Vec2(0, -36), size: Vec2(210, 74), fillColor: felt, strokeColor: outline, strokeWidth: 3.5, hasFill: true, hasStroke: true, cornerRadius: 6),
                    PrimitiveShape(
                        kind: .polygon,
                        points: [Vec2(-112, -70), Vec2(112, -70), Vec2(62, -138), Vec2(-62, -138)],
                        fillColor: felt, strokeColor: outline, strokeWidth: 3.5, hasFill: true, hasStroke: true
                    ),
                    // Shanyrak crown
                    PrimitiveShape(kind: .rect, start: Vec2(0, -142), size: Vec2(74, 16), fillColor: CodableColor(hex: "#B45309"), strokeColor: outline, strokeWidth: 2.5, hasFill: true, hasStroke: true, cornerRadius: 6),
                    // Decorative belt
                    PrimitiveShape(kind: .rect, start: Vec2(0, -70), size: Vec2(216, 12), fillColor: accent, strokeColor: outline, strokeWidth: 2, hasFill: true, hasStroke: true, cornerRadius: 3),
                    // Door
                    PrimitiveShape(kind: .rect, start: Vec2(0, -26), size: Vec2(52, 54), fillColor: door, strokeColor: outline, strokeWidth: 3, hasFill: true, hasStroke: true, cornerRadius: 6)
                ]
            )
        ]
        return LibraryItem(name: "Юрта (Киіз үй)", category: .prop, description: "Традиционная казахская юрта для фона/сцены", isBuiltIn: true, bones: bones)
    }
}
