import SwiftUI
import UIKit

/// High-FPS (60–120 Hz ProMotion) interactive canvas using UIKit + CoreGraphics + CADisplayLink
/// for exact Drawing Cartoons 2 single-finger joint rigging and two-finger camera gestures.
public struct EditorCanvasView: UIViewRepresentable {
    @ObservedObject var viewModel: EditorViewModel

    public init(viewModel: EditorViewModel) {
        self.viewModel = viewModel
    }

    public func makeUIView(context: Context) -> CanvasHostUIView {
        let view = CanvasHostUIView(viewModel: viewModel)
        return view
    }

    public func updateUIView(_ uiView: CanvasHostUIView, context: Context) {
        uiView.viewModel = viewModel
        uiView.setNeedsDisplay()
    }
}

public final class CanvasHostUIView: UIView, UIGestureRecognizerDelegate {
    weak var viewModel: EditorViewModel?

    private var displayLink: CADisplayLink?
    private var lastFrameTimestamp: CFTimeInterval = 0
    private var frameCounter: Int = 0
    private var fpsAccumulator: Double = 0

    // Single-finger drag state
    private enum DragTarget {
        case none
        case boneRoot(itemID: UUID, boneID: UUID, startOffset: Vec2, startWorld: Vec2)
        case boneRotate(itemID: UUID, boneID: UUID, pivotWorld: Vec2, startBoneAngle: Double, startPointerAngle: Double)
        case boneIK(itemID: UUID, parentBone: BoneDefinition, childBone: BoneDefinition)
        case boneScale(itemID: UUID, boneID: UUID, startScaleX: Double, startScaleY: Double, startScreen: CGPoint)
        case bubble(bubbleID: UUID, startPos: Vec2, startWorld: Vec2)
        case panCamera(startPos: Vec2, startScreen: CGPoint)
    }

    private var dragTarget: DragTarget = .none
    private var twoFingerStartCamera: CameraState?

    init(viewModel: EditorViewModel) {
        self.viewModel = viewModel
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        contentMode = .redraw

        setupGestures()
        setupDisplayLink()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        displayLink?.invalidate()
    }

    private func setupDisplayLink() {
        let link = CADisplayLink(target: self, selector: #selector(onDisplayLink(_:)))
        if #available(iOS 15.0, *) {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        }
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func onDisplayLink(_ link: CADisplayLink) {
        let dt = lastFrameTimestamp == 0 ? 0.016 : (link.timestamp - lastFrameTimestamp)
        lastFrameTimestamp = link.timestamp

        frameCounter += 1
        fpsAccumulator += dt
        if fpsAccumulator >= 0.5 {
            let fps = Int((Double(frameCounter) / fpsAccumulator).rounded())
            frameCounter = 0
            fpsAccumulator = 0
            Task { @MainActor [weak self] in
                if self?.viewModel?.appearance.showFPSCounter == true {
                    self?.viewModel?.liveFPS = fps
                }
            }
        }

        if viewModel?.isPlaying == true {
            setNeedsDisplay()
        }
    }

    private func setupGestures() {
        let singlePan = UIPanGestureRecognizer(target: self, action: #selector(handleSinglePan(_:)))
        singlePan.minimumNumberOfTouches = 1
        singlePan.maximumNumberOfTouches = 1
        singlePan.delegate = self
        addGestureRecognizer(singlePan)

        let twoPan = UIPanGestureRecognizer(target: self, action: #selector(handleTwoFingerPan(_:)))
        twoPan.minimumNumberOfTouches = 2
        twoPan.maximumNumberOfTouches = 2
        twoPan.delegate = self
        addGestureRecognizer(twoPan)

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.delegate = self
        addGestureRecognizer(pinch)

        let rotate = UIRotationGestureRecognizer(target: self, action: #selector(handleRotate(_:)))
        rotate.delegate = self
        addGestureRecognizer(rotate)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.numberOfTapsRequired = 1
        tap.delegate = self
        addGestureRecognizer(tap)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        doubleTap.delegate = self
        addGestureRecognizer(doubleTap)
        tap.require(toFail: doubleTap)

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.38
        longPress.delegate = self
        addGestureRecognizer(longPress)
    }

    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // Allow simultaneous pinch + rotate + two-finger pan like DC2 camera navigation!
        let multi: Set<ObjectIdentifier> = [
            ObjectIdentifier(UIPinchGestureRecognizer.self),
            ObjectIdentifier(UIRotationGestureRecognizer.self)
        ]
        let t1 = ObjectIdentifier(type(of: gestureRecognizer))
        let t2 = ObjectIdentifier(type(of: otherGestureRecognizer))
        if multi.contains(t1) || multi.contains(t2) { return true }
        if let p1 = gestureRecognizer as? UIPanGestureRecognizer, p1.minimumNumberOfTouches == 2 { return true }
        if let p2 = otherGestureRecognizer as? UIPanGestureRecognizer, p2.minimumNumberOfTouches == 2 { return true }
        return false
    }

    // MARK: - Rendering

    public override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), let vm = viewModel else { return }

        var opts = FrameRenderer.RenderOptions()
        opts.appearance = vm.appearance
        opts.showFrameBounds = !vm.isPlaying
        opts.showGrid = !vm.isPlaying && vm.appearance.gridStyle != .off
        opts.showGuides = !vm.isPlaying && vm.appearance.showGuides
        opts.showPivots = !vm.isPlaying
        opts.showOnionSkin = !vm.isPlaying && vm.project.onionSkinEnabled
        opts.selectedItemID = vm.selectedItemID
        opts.selectedBoneID = vm.selectedBoneID
        opts.selectedBubbleID = vm.selectedBubbleID
        opts.timeSeconds = vm.playbackTimeSeconds
        opts.applyCameraShake = vm.isPlaying
        opts.prevFrames = vm.prevOnionFrames
        opts.nextFrames = vm.nextOnionFrames

        // When editing, view through interactive canvasCamera unless playing back the animated camera track.
        if !vm.isPlaying {
            opts.overrideCamera = vm.canvasCamera
        }

        FrameRenderer.draw(
            in: ctx,
            viewSize: rect.size,
            project: vm.project,
            frame: vm.currentFrame,
            options: opts
        )
    }

    // MARK: - Hit Testing Helpers

    private func hitTestBubble(world: Vec2, frame: AnimationFrame) -> TextBubble? {
        for bub in frame.textBubbles.sorted(by: { $0.zIndex > $1.zIndex }) {
            let halfW = max(55.0, Double(bub.text.count) * bub.fontSize * 0.34) * bub.scale
            let halfH = max(28.0, bub.fontSize * 1.15) * bub.scale
            if abs(world.x - bub.position.x) <= halfW && abs(world.y - bub.position.y) <= halfH {
                return bub
            }
        }
        return nil
    }

    // MARK: - Tap / Double Tap / Long Press

    @objc private func handleTap(_ gr: UITapGestureRecognizer) {
        guard let vm = viewModel, !vm.isPlaying else { return }
        let pt = gr.location(in: self)
        let world = AnimationEngine.screenToWorld(point: pt, viewSize: bounds.size, camera: vm.canvasCamera)

        if let bub = hitTestBubble(world: world, frame: vm.currentFrame) {
            vm.selectedBubbleID = bub.id
            vm.selectedItemID = nil
            vm.selectedBoneID = nil
            vm.showRadialMenu = false
            setNeedsDisplay()
            return
        }

        let transforms = AnimationEngine.computeAllTransforms(items: vm.project.items, frame: vm.currentFrame)
        let hitRadius = max(24.0, (vm.appearance.pivotRadius * 2.2) / max(0.3, vm.canvasCamera.zoom))
        if let hit = AnimationEngine.hitTestBone(worldPoint: world, items: vm.project.items, transforms: transforms, pivotHitRadius: hitRadius) {
            vm.selectedItemID = hit.itemID
            vm.selectedBoneID = hit.boneID
            vm.selectedBubbleID = nil
            vm.showRadialMenu = false
        } else {
            vm.showRadialMenu = false
        }
        setNeedsDisplay()
    }

    @objc private func handleDoubleTap(_ gr: UITapGestureRecognizer) {
        guard let vm = viewModel, !vm.isPlaying else { return }
        let pt = gr.location(in: self)
        let world = AnimationEngine.screenToWorld(point: pt, viewSize: bounds.size, camera: vm.canvasCamera)

        if let bub = hitTestBubble(world: world, frame: vm.currentFrame) {
            vm.selectedBubbleID = bub.id
            vm.selectedItemID = nil
            vm.radialMenuAnchor = clampAnchor(pt)
            vm.showRadialMenu = true
            setNeedsDisplay()
            return
        }

        let transforms = AnimationEngine.computeAllTransforms(items: vm.project.items, frame: vm.currentFrame)
        let hitRadius = max(28.0, (vm.appearance.pivotRadius * 2.5) / max(0.3, vm.canvasCamera.zoom))
        if let hit = AnimationEngine.hitTestBone(worldPoint: world, items: vm.project.items, transforms: transforms, pivotHitRadius: hitRadius) {
            vm.selectedItemID = hit.itemID
            vm.selectedBoneID = hit.boneID
            vm.selectedBubbleID = nil
            vm.radialMenuAnchor = clampAnchor(pt)
            vm.showRadialMenu = true
            setNeedsDisplay()
        }
    }

    @objc private func handleLongPress(_ gr: UILongPressGestureRecognizer) {
        guard gr.state == .began, let vm = viewModel, !vm.isPlaying else { return }
        let pt = gr.location(in: self)
        let world = AnimationEngine.screenToWorld(point: pt, viewSize: bounds.size, camera: vm.canvasCamera)

        if let bub = hitTestBubble(world: world, frame: vm.currentFrame) {
            vm.selectedBubbleID = bub.id
            vm.selectedItemID = nil
            vm.radialMenuAnchor = clampAnchor(pt)
            vm.showRadialMenu = true
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            setNeedsDisplay()
            return
        }

        let transforms = AnimationEngine.computeAllTransforms(items: vm.project.items, frame: vm.currentFrame)
        let hitRadius = max(32.0, (vm.appearance.pivotRadius * 2.8) / max(0.3, vm.canvasCamera.zoom))
        if let hit = AnimationEngine.hitTestBone(worldPoint: world, items: vm.project.items, transforms: transforms, pivotHitRadius: hitRadius) {
            vm.selectedItemID = hit.itemID
            vm.selectedBoneID = hit.boneID
            vm.selectedBubbleID = nil
            vm.radialMenuAnchor = clampAnchor(pt)
            vm.showRadialMenu = true
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            setNeedsDisplay()
        } else if vm.selectedItemID != nil || vm.selectedBubbleID != nil {
            vm.radialMenuAnchor = clampAnchor(pt)
            vm.showRadialMenu = true
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private func clampAnchor(_ pt: CGPoint) -> CGPoint {
        let margin: CGFloat = 120
        return CGPoint(
            x: max(margin, min(bounds.width - margin, pt.x)),
            y: max(margin, min(bounds.height - margin, pt.y))
        )
    }

    // MARK: - Single-Finger Rigging / IK / Move / Scale

    @objc private func handleSinglePan(_ gr: UIPanGestureRecognizer) {
        guard let vm = viewModel, !vm.isPlaying else { return }
        let pt = gr.location(in: self)
        let world = AnimationEngine.screenToWorld(point: pt, viewSize: bounds.size, camera: vm.canvasCamera)

        switch gr.state {
        case .began:
            vm.showRadialMenu = false

            if vm.toolMode == .camera {
                dragTarget = .panCamera(startPos: vm.canvasCamera.position, startScreen: pt)
                return
            }

            if vm.toolMode == .scale, let itemID = vm.selectedItemID, let boneID = vm.selectedBoneID {
                vm.pushUndoSnapshot()
                let pose = vm.currentFrame.itemPoses[itemID]?[boneID] ?? BonePose()
                dragTarget = .boneScale(itemID: itemID, boneID: boneID, startScaleX: pose.scaleX, startScaleY: pose.scaleY, startScreen: pt)
                return
            }

            // Check text bubbles first
            if let bub = hitTestBubble(world: world, frame: vm.currentFrame) {
                vm.pushUndoSnapshot()
                vm.selectedBubbleID = bub.id
                vm.selectedItemID = nil
                vm.selectedBoneID = nil
                dragTarget = .bubble(bubbleID: bub.id, startPos: bub.position, startWorld: world)
                return
            }

            let transforms = AnimationEngine.computeAllTransforms(items: vm.project.items, frame: vm.currentFrame)
            let hitRadius = max(28.0, (vm.appearance.pivotRadius * 2.6) / max(0.3, vm.canvasCamera.zoom))

            if let hit = AnimationEngine.hitTestBone(worldPoint: world, items: vm.project.items, transforms: transforms, pivotHitRadius: hitRadius),
               let item = vm.project.items.first(where: { $0.id == hit.itemID }),
               let bone = item.bone(id: hit.boneID),
               let bt = transforms[item.id]?[bone.id] {

                vm.pushUndoSnapshot()
                vm.selectedItemID = item.id
                vm.selectedBoneID = bone.id
                vm.selectedBubbleID = nil

                if vm.toolMode == .move || bone.isRoot {
                    if let root = item.rootBone {
                        vm.selectedBoneID = root.id
                        let pose = vm.currentFrame.itemPoses[item.id]?[root.id] ?? BonePose()
                        dragTarget = .boneRoot(itemID: item.id, boneID: root.id, startOffset: pose.offset, startWorld: world)
                    }
                } else if hit.hitEnd && bone.supportsIK && item.ikEnabled,
                          let pid = bone.parentID,
                          let parent = item.bone(id: pid) {
                    dragTarget = .boneIK(itemID: item.id, parentBone: parent, childBone: bone)
                } else {
                    // Rotate bone around its joint pivot
                    let pose = vm.currentFrame.itemPoses[item.id]?[bone.id] ?? BonePose()
                    let ptrAngle = atan2(world.y - bt.worldStart.y, world.x - bt.worldStart.x)
                    dragTarget = .boneRotate(
                        itemID: item.id,
                        boneID: bone.id,
                        pivotWorld: bt.worldStart,
                        startBoneAngle: pose.angle,
                        startPointerAngle: ptrAngle
                    )
                }
            } else {
                // Pan canvas smoothly when dragging empty background
                dragTarget = .panCamera(startPos: vm.canvasCamera.position, startScreen: pt)
            }

        case .changed:
            switch dragTarget {
            case .none:
                break

            case .panCamera(let startPos, let startScreen):
                let dx = Double(pt.x - startScreen.x) / max(0.05, vm.canvasCamera.zoom)
                let dy = Double(pt.y - startScreen.y) / max(0.05, vm.canvasCamera.zoom)
                let c = cos(-vm.canvasCamera.rotation), s = sin(-vm.canvasCamera.rotation)
                let rdx = dx * c - dy * s
                let rdy = dx * s + dy * c
                vm.canvasCamera.position = Vec2(startPos.x - rdx, startPos.y - rdy)

            case .bubble(let bubbleID, let startPos, let startWorld):
                if let idx = vm.project.frames[vm.currentFrameIndex].textBubbles.firstIndex(where: { $0.id == bubbleID }) {
                    vm.project.frames[vm.currentFrameIndex].textBubbles[idx].position = startPos + (world - startWorld)
                }

            case .boneRoot(let itemID, let boneID, let startOffset, let startWorld):
                var pose = vm.project.frames[vm.currentFrameIndex].itemPoses[itemID]?[boneID] ?? BonePose()
                let delta = world - startWorld
                pose.offset = startOffset + delta
                vm.project.frames[vm.currentFrameIndex].itemPoses[itemID, default: [:]][boneID] = pose

            case .boneRotate(let itemID, let boneID, let pivotWorld, let startBoneAngle, let startPointerAngle):
                let curAngle = atan2(world.y - pivotWorld.y, world.x - pivotWorld.x)
                let delta = curAngle - startPointerAngle
                var pose = vm.project.frames[vm.currentFrameIndex].itemPoses[itemID]?[boneID] ?? BonePose()
                pose.angle = startBoneAngle + delta
                vm.project.frames[vm.currentFrameIndex].itemPoses[itemID, default: [:]][boneID] = pose

            case .boneIK(let itemID, let parentBone, let childBone):
                if let item = vm.project.items.first(where: { $0.id == itemID }) {
                    AnimationEngine.solveTwoBoneIK(
                        item: item,
                        parentBone: parentBone,
                        childBone: childBone,
                        targetWorld: world,
                        frame: &vm.project.frames[vm.currentFrameIndex]
                    )
                }

            case .boneScale(let itemID, let boneID, let sx0, let sy0, let startScreen):
                let dx = Double(pt.x - startScreen.x) / 100.0
                let dy = Double(startScreen.y - pt.y) / 100.0
                var pose = vm.project.frames[vm.currentFrameIndex].itemPoses[itemID]?[boneID] ?? BonePose()
                pose.scaleX = max(0.25, min(3.5, sx0 + dx))
                pose.scaleY = max(0.25, min(3.5, sy0 + dy))
                vm.project.frames[vm.currentFrameIndex].itemPoses[itemID, default: [:]][boneID] = pose
            }
            setNeedsDisplay()

        case .ended, .cancelled:
            if case .panCamera = dragTarget {
                // Camera pan doesn't dirty thumbnails
            } else if case .none = dragTarget {
                // Nothing
            } else {
                vm.markDirty(refreshThumbnail: true)
            }
            dragTarget = .none

        default:
            break
        }
    }

    // MARK: - Two-Finger Camera Gestures (Zoom, Rotate, Pan)

    @objc private func handleTwoFingerPan(_ gr: UIPanGestureRecognizer) {
        guard let vm = viewModel, !vm.isPlaying else { return }
        if gr.state == .began {
            twoFingerStartCamera = vm.canvasCamera
        }
        guard gr.state == .changed else { return }
        let t = gr.translation(in: self)
        let dx = Double(t.x) / max(0.05, vm.canvasCamera.zoom)
        let dy = Double(t.y) / max(0.05, vm.canvasCamera.zoom)
        let c = cos(-vm.canvasCamera.rotation), s = sin(-vm.canvasCamera.rotation)
        vm.canvasCamera.position = vm.canvasCamera.position - Vec2(dx * c - dy * s, dx * s + dy * c)
        gr.setTranslation(.zero, in: self)
        setNeedsDisplay()
    }

    @objc private func handlePinch(_ gr: UIPinchGestureRecognizer) {
        guard let vm = viewModel, !vm.isPlaying else { return }
        if gr.state == .changed {
            vm.canvasCamera.zoom = max(0.15, min(5.0, vm.canvasCamera.zoom * Double(gr.scale)))
            gr.scale = 1.0
            setNeedsDisplay()
        }
    }

    @objc private func handleRotate(_ gr: UIRotationGestureRecognizer) {
        guard let vm = viewModel, !vm.isPlaying else { return }
        if gr.state == .changed {
            vm.canvasCamera.rotation += Double(gr.rotation)
            gr.rotation = 0
            setNeedsDisplay()
        }
    }
}
