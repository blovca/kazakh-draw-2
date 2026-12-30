import Foundation
import CoreGraphics

/// World-space computed transform for a single bone.
public struct ComputedBoneTransform {
    public var bone: BoneDefinition
    public var itemID: UUID
    public var worldStart: Vec2
    public var worldEnd: Vec2
    public var worldAngle: Double
    public var worldScaleX: Double
    public var worldScaleY: Double
    public var worldOpacity: Double
    public var worldFlipX: Bool
    public var transform: CGAffineTransform
    public var combinedZ: Double
}

/// Core animation math: FK hierarchy, 2-bone analytical IK, tweening, camera shake, and hit-testing.
public enum AnimationEngine {

    /// Builds an interpolated frame between `keyIndex` and `keyIndex + 1` at normalized `t` in [0, 1].
    public static func sampleFrame(project: CartoonProject, keyIndex: Int, t: Double) -> AnimationFrame {
        guard !project.frames.isEmpty else { return AnimationFrame() }
        let idxA = max(0, min(project.frames.count - 1, keyIndex))
        if t <= 0.0001 || idxA == project.frames.count - 1 {
            return project.frames[idxA]
        }
        let idxB = idxA + 1
        let a = project.frames[idxA]
        let b = project.frames[idxB]
        let k = max(0, min(1, t))

        var result = AnimationFrame(
            id: a.id,
            itemPoses: [:],
            itemOpacities: [:],
            itemFlipX: [:],
            textBubbles: [],
            camera: CameraState.lerp(a.camera, b.camera, t: k),
            isCameraKeyframe: false
        )

        for item in project.items {
            let posesA = a.itemPoses[item.id] ?? [:]
            let posesB = b.itemPoses[item.id] ?? [:]
            var merged: [UUID: BonePose] = [:]
            for bone in item.bones {
                let pa = posesA[bone.id] ?? BonePose()
                let pb = posesB[bone.id] ?? BonePose()
                merged[bone.id] = BonePose.lerp(pa, pb, t: k)
            }
            result.itemPoses[item.id] = merged
            let opA = a.itemOpacities[item.id] ?? 1.0
            let opB = b.itemOpacities[item.id] ?? 1.0
            result.itemOpacities[item.id] = opA + (opB - opA) * k
            result.itemFlipX[item.id] = k < 0.5 ? (a.itemFlipX[item.id] ?? false) : (b.itemFlipX[item.id] ?? false)
        }

        // Interpolate matching text bubbles by ID
        let bMap = Dictionary(uniqueKeysWithValues: b.textBubbles.map { ($0.id, $0) })
        for bubA in a.textBubbles {
            if let bubB = bMap[bubA.id] {
                result.textBubbles.append(TextBubble.lerp(bubA, bubB, t: k))
            } else {
                result.textBubbles.append(bubA)
            }
        }

        return result
    }

    /// Evaluates deterministic camera shake offset at a given playback time in seconds.
    public static func cameraShakeOffset(camera: CameraState, timeSeconds: Double) -> Vec2 {
        guard camera.shakeIntensity > 0.01 else { return .zero }
        let f = camera.shakeFrequency
        let dx = sin(timeSeconds * f * 1.37) * cos(timeSeconds * f * 0.73) * camera.shakeIntensity
        let dy = cos(timeSeconds * f * 1.19) * sin(timeSeconds * f * 0.89) * camera.shakeIntensity
        return Vec2(dx, dy)
    }

    /// Solves FK transforms for every item & bone in the frame (respecting cross-item attachments).
    public static func computeAllTransforms(
        items: [SceneItem],
        frame: AnimationFrame
    ) -> [UUID: [UUID: ComputedBoneTransform]] {
        var output: [UUID: [UUID: ComputedBoneTransform]] = [:]
        var visiting: Set<UUID> = []

        func solveItem(_ item: SceneItem) -> [UUID: ComputedBoneTransform] {
            if let cached = output[item.id] { return cached }
            if visiting.contains(item.id) { return [:] } // cycle protection
            visiting.insert(item.id)

            var attachTransform: CGAffineTransform? = nil
            var attachAngle: Double = 0
            var attachOpacity: Double = 1.0
            if let att = item.attachment,
               let targetItem = items.first(where: { $0.id == att.targetItemID }) {
                let targetMap = solveItem(targetItem)
                if let tb = targetMap[att.targetBoneID] {
                    attachTransform = tb.transform.translatedBy(x: att.localOffset.x, y: att.localOffset.y)
                    attachAngle = tb.worldAngle
                    attachOpacity = tb.worldOpacity
                }
            }

            let boneMap = Dictionary(uniqueKeysWithValues: item.bones.map { ($0.id, $0) })
            let poses = frame.itemPoses[item.id] ?? [:]
            let itemOpacity = (frame.itemOpacities[item.id] ?? 1.0) * attachOpacity
            let itemFlip = frame.itemFlipX[item.id] ?? false

            var solved: [UUID: ComputedBoneTransform] = [:]
            var solvingBone: Set<UUID> = []

            func solveBone(_ bone: BoneDefinition) -> ComputedBoneTransform {
                if let c = solved[bone.id] { return c }
                if solvingBone.contains(bone.id) {
                    return ComputedBoneTransform(
                        bone: bone, itemID: item.id, worldStart: .zero, worldEnd: Vec2(0, bone.length),
                        worldAngle: 0, worldScaleX: 1, worldScaleY: 1, worldOpacity: itemOpacity,
                        worldFlipX: itemFlip, transform: .identity, combinedZ: Double(item.zIndex)
                    )
                }
                solvingBone.insert(bone.id)

                let pose = poses[bone.id] ?? BonePose()
                let baseTransform: CGAffineTransform
                let parentAngle: Double
                let parentScaleX: Double
                let parentScaleY: Double
                let parentOpacity: Double
                let parentFlip: Bool

                if let pid = bone.parentID, let parent = boneMap[pid] {
                    let pt = solveBone(parent)
                    baseTransform = pt.transform
                    parentAngle = pt.worldAngle
                    parentScaleX = pt.worldScaleX
                    parentScaleY = pt.worldScaleY
                    parentOpacity = pt.worldOpacity
                    parentFlip = pt.worldFlipX
                } else {
                    baseTransform = attachTransform ?? .identity
                    parentAngle = attachAngle
                    parentScaleX = 1.0
                    parentScaleY = 1.0
                    parentOpacity = itemOpacity
                    parentFlip = itemFlip
                }

                let localAngle = bone.restAngle + pose.angle
                let localPos = bone.restOffset + pose.offset
                let flipSign: Double = (pose.flipX ? -1.0 : 1.0)

                var t = baseTransform
                    .translatedBy(x: localPos.x, y: localPos.y)
                    .rotated(by: localAngle)
                    .scaledBy(x: pose.scaleX * (bone.isRoot && itemFlip ? -1.0 : 1.0) * flipSign, y: pose.scaleY)

                let startPt = CGPoint.zero.applying(t)
                let endPt = CGPoint(x: 0, y: bone.length).applying(t)
                let result = ComputedBoneTransform(
                    bone: bone,
                    itemID: item.id,
                    worldStart: Vec2(startPt),
                    worldEnd: Vec2(endPt),
                    worldAngle: parentAngle + localAngle,
                    worldScaleX: parentScaleX * pose.scaleX,
                    worldScaleY: parentScaleY * pose.scaleY,
                    worldOpacity: max(0, min(1, parentOpacity * pose.opacity)),
                    worldFlipX: parentFlip != pose.flipX,
                    transform: t,
                    combinedZ: Double(item.zIndex) * 100.0 + Double(bone.zOrder)
                )
                solved[bone.id] = result
                return result
            }

            for bone in item.bones {
                _ = solveBone(bone)
            }

            output[item.id] = solved
            visiting.remove(item.id)
            return solved
        }

        for item in items {
            _ = solveItem(item)
        }
        return output
    }

    /// Simple analytical 2-bone Inverse Kinematics (IK) solver.
    /// Moves `parentBone` and `childBone` so the tip of `childBone` reaches `targetWorld`.
    public static func solveTwoBoneIK(
        item: SceneItem,
        parentBone: BoneDefinition,
        childBone: BoneDefinition,
        targetWorld: Vec2,
        frame: inout AnimationFrame
    ) {
        let transforms = computeAllTransforms(items: [item], frame: frame)
        guard let itemTransforms = transforms[item.id],
              let pTrans = itemTransforms[parentBone.id],
              let cTrans = itemTransforms[childBone.id] else {
            return
        }

        let origin = pTrans.worldStart
        let l1 = max(1, parentBone.length * abs(pTrans.worldScaleY))
        let l2 = max(1, childBone.length * abs(cTrans.worldScaleY))

        let toTarget = targetWorld - origin
        let rawDist = toTarget.length
        let dist = max(abs(l1 - l2) + 0.5, min(l1 + l2 - 0.5, rawDist))

        // Base angle from origin to target (our bone points along local +Y, so angle 0 is (0, +1))
        let targetAngle = atan2(toTarget.y, toTarget.x) - .pi / 2.0

        // Law of cosines
        let cosA = max(-1, min(1, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)))
        let angleA = acos(cosA)
        let cosB = max(-1, min(1, (l1 * l1 + l2 * l2 - dist * dist) / (2 * l1 * l2)))
        let angleB = acos(cosB)

        let bend = childBone.ikBendSign >= 0 ? 1.0 : -1.0
        let desiredParentWorldAngle = targetAngle + bend * angleA
        let desiredChildLocalAngle = -bend * (.pi - angleB)

        // Compute parent's parent world angle so we store the correct local angle
        var grandParentAngle: Double = 0
        if let gpID = parentBone.parentID, let gpTrans = itemTransforms[gpID] {
            grandParentAngle = gpTrans.worldAngle
        }

        var parentPose = frame.itemPoses[item.id]?[parentBone.id] ?? BonePose()
        parentPose.angle = desiredParentWorldAngle - grandParentAngle - parentBone.restAngle
        frame.itemPoses[item.id, default: [:]][parentBone.id] = parentPose

        var childPose = frame.itemPoses[item.id]?[childBone.id] ?? BonePose()
        childPose.angle = desiredChildLocalAngle - childBone.restAngle
        frame.itemPoses[item.id, default: [:]][childBone.id] = childPose
    }

    /// Converts screen point inside canvas view to world coordinates.
    public static func screenToWorld(point: CGPoint, viewSize: CGSize, camera: CameraState) -> Vec2 {
        let cx = Double(viewSize.width) / 2.0
        let cy = Double(viewSize.height) / 2.0
        var dx = (Double(point.x) - cx) / max(0.05, camera.zoom)
        var dy = (Double(point.y) - cy) / max(0.05, camera.zoom)
        // Inverse rotate
        let cosR = cos(-camera.rotation)
        let sinR = sin(-camera.rotation)
        let rx = dx * cosR - dy * sinR
        let ry = dx * sinR + dy * cosR
        dx = rx + camera.position.x
        dy = ry + camera.position.y
        return Vec2(dx, dy)
    }

    /// Converts world coordinates to screen point inside canvas view.
    public static func worldToScreen(world: Vec2, viewSize: CGSize, camera: CameraState) -> CGPoint {
        let dx = world.x - camera.position.x
        let dy = world.y - camera.position.y
        let cosR = cos(camera.rotation)
        let sinR = sin(camera.rotation)
        let rx = dx * cosR - dy * sinR
        let ry = dx * sinR + dy * cosR
        let sx = rx * camera.zoom + Double(viewSize.width) / 2.0
        let sy = ry * camera.zoom + Double(viewSize.height) / 2.0
        return CGPoint(x: sx, y: sy)
    }

    /// Finds the closest bone pivot or bone segment to a world point.
    public static func hitTestBone(
        worldPoint: Vec2,
        items: [SceneItem],
        transforms: [UUID: [UUID: ComputedBoneTransform]],
        pivotHitRadius: Double
    ) -> (itemID: UUID, boneID: UUID, hitEnd: Bool)? {
        var best: (itemID: UUID, boneID: UUID, hitEnd: Bool, score: Double)?

        for item in items.reversed() where item.isVisible {
            guard let itemT = transforms[item.id] else { continue }
            for bone in item.bones.sorted(by: { $0.zOrder > $1.zOrder }) {
                guard let bt = itemT[bone.id] else { continue }

                // Check tip pivot for IK-capable bones first (so dragging end of arm/leg triggers IK intuitively)
                if bone.supportsIK && bone.length > 5 {
                    let dEnd = worldPoint.distance(to: bt.worldEnd)
                    if dEnd <= pivotHitRadius * 1.25 {
                        let score = dEnd - 4
                        if best == nil || score < best!.score {
                            best = (item.id, bone.id, true, score)
                        }
                    }
                }

                // Check base pivot
                let dStart = worldPoint.distance(to: bt.worldStart)
                if dStart <= pivotHitRadius * 1.35 {
                    let score = dStart
                    if best == nil || score < best!.score {
                        best = (item.id, bone.id, false, score)
                    }
                }
            }
        }
        return best.map { ($0.itemID, $0.boneID, $0.hitEnd) }
    }
}
