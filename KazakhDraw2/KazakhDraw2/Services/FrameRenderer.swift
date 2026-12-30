import Foundation
import CoreGraphics
import UIKit

/// High-performance CoreGraphics renderer shared by the interactive canvas, timeline thumbnails, and MP4/GIF/PNG exporter.
public enum FrameRenderer {

    public struct RenderOptions {
        public var showGrid: Bool = false
        public var showGuides: Bool = false
        public var showPivots: Bool = false
        public var showOnionSkin: Bool = false
        public var showFrameBounds: Bool = false
        public var selectedItemID: UUID? = nil
        public var selectedBoneID: UUID? = nil
        public var selectedBubbleID: UUID? = nil
        public var appearance: AppearanceSettings = .classicDefault
        public var timeSeconds: Double = 0
        public var applyCameraShake: Bool = true
        public var overrideCamera: CameraState? = nil
        public var prevFrames: [AnimationFrame] = []
        public var nextFrames: [AnimationFrame] = []

        public init() {}
    }

    /// Renders a single frame into a UIImage (used for thumbnails and export).
    public static func renderToImage(
        project: CartoonProject,
        frame: AnimationFrame,
        size: CGSize,
        options: RenderOptions = RenderOptions()
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            draw(
                in: ctx.cgContext,
                viewSize: size,
                project: project,
                frame: frame,
                options: options
            )
        }
    }

    /// Main drawing entry point for both live editor and offline export.
    public static func draw(
        in ctx: CGContext,
        viewSize: CGSize,
        project: CartoonProject,
        frame: AnimationFrame,
        options: RenderOptions
    ) {
        ctx.saveGState()
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        let canvasRect = CGRect(origin: .zero, size: viewSize)

        // 1. Background fill
        if options.showFrameBounds {
            ctx.setFillColor(options.appearance.palette.canvasOuterBg.cgColor)
            ctx.fill(canvasRect)
        } else {
            drawBackground(in: ctx, rect: canvasRect, bg: project.background)
        }

        // Compute effective camera + shake
        var cam = options.overrideCamera ?? frame.camera
        if options.applyCameraShake && cam.shakeIntensity > 0.01 {
            let shake = AnimationEngine.cameraShakeOffset(camera: cam, timeSeconds: options.timeSeconds)
            cam.position = cam.position + shake
        }

        // Apply camera transform
        ctx.saveGState()
        ctx.translateBy(x: viewSize.width / 2.0, y: viewSize.height / 2.0)
        ctx.scaleBy(x: cam.zoom, y: cam.zoom)
        ctx.rotate(by: cam.rotation)
        ctx.translateBy(x: -cam.position.x, y: -cam.position.y)

        // Draw scene rectangle background inside world space when editor bounds are shown
        let sceneRect = CGRect(
            x: -project.canvasWidth / 2.0,
            y: -project.canvasHeight / 2.0,
            width: project.canvasWidth,
            height: project.canvasHeight
        )
        if options.showFrameBounds {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 6), blur: 18, color: UIColor.black.withAlphaComponent(0.35).cgColor)
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fill(sceneRect)
            ctx.restoreGState()

            ctx.saveGState()
            ctx.clip(to: sceneRect)
            drawBackground(in: ctx, rect: sceneRect, bg: project.background)
            ctx.restoreGState()
        }

        // 2. Grid & guides
        if options.showGrid && options.appearance.gridStyle != .off {
            drawGrid(in: ctx, rect: sceneRect, appearance: options.appearance, zoom: cam.zoom)
        }
        if options.showGuides {
            drawGuides(in: ctx, rect: sceneRect, appearance: options.appearance, zoom: cam.zoom)
        }

        // 3. Onion Skin (previous & next frames tinted)
        if options.showOnionSkin && project.onionSkinEnabled {
            for (i, pf) in options.prevFrames.enumerated() {
                let falloff = 1.0 - Double(i) * 0.35
                drawSceneItems(
                    in: ctx,
                    items: project.items,
                    frame: pf,
                    tint: options.appearance.onionPrevColor,
                    opacityMultiplier: max(0.1, options.appearance.onionOpacity * falloff)
                )
            }
            for (i, nf) in options.nextFrames.enumerated() {
                let falloff = 1.0 - Double(i) * 0.35
                drawSceneItems(
                    in: ctx,
                    items: project.items,
                    frame: nf,
                    tint: options.appearance.onionNextColor,
                    opacityMultiplier: max(0.1, options.appearance.onionOpacity * falloff)
                )
            }
        }

        // 4. Main rigged items & text bubbles
        let transforms = AnimationEngine.computeAllTransforms(items: project.items, frame: frame)
        drawSceneItems(in: ctx, items: project.items, frame: frame, precomputed: transforms)

        for bubble in frame.textBubbles.sorted(by: { $0.zIndex < $1.zIndex }) {
            let isSelected = (options.selectedBubbleID == bubble.id) && options.showPivots
            drawTextBubble(in: ctx, bubble: bubble, isSelected: isSelected, accent: options.appearance.activeAccent)
        }

        // 5. Scene frame border overlay
        if options.showFrameBounds {
            ctx.saveGState()
            ctx.setStrokeColor(options.appearance.activeAccent.withAlpha(0.75).cgColor)
            ctx.setLineWidth(max(1.5, 2.0 / max(0.2, cam.zoom)))
            ctx.stroke(sceneRect)
            ctx.restoreGState()
        }

        // 6. Skeletal bone lines & colored pivot dots (editor mode only)
        if options.showPivots {
            drawRigOverlay(
                in: ctx,
                items: project.items,
                transforms: transforms,
                appearance: options.appearance,
                selectedItemID: options.selectedItemID,
                selectedBoneID: options.selectedBoneID,
                zoom: cam.zoom
            )
        }

        ctx.restoreGState()
        ctx.restoreGState()
    }

    // MARK: - Background

    private static func drawBackground(in ctx: CGContext, rect: CGRect, bg: SceneBackground) {
        ctx.saveGState()
        switch bg.mode {
        case .solid:
            ctx.setFillColor(bg.solidColor.cgColor)
            ctx.fill(rect)
        case .gradient:
            let colors = [bg.gradientStart.cgColor, bg.gradientEnd.cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                let rad = bg.gradientAngleDegrees * .pi / 180.0
                let cx = rect.midX, cy = rect.midY
                let diag = hypot(rect.width, rect.height) * 0.5
                let start = CGPoint(x: cx - cos(rad) * diag, y: cy - sin(rad) * diag)
                let end = CGPoint(x: cx + cos(rad) * diag, y: cy + sin(rad) * diag)
                ctx.drawLinearGradient(grad, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
        case .image:
            ctx.setFillColor(bg.solidColor.cgColor)
            ctx.fill(rect)
            if let img = MediaStorage.shared.loadImage(fileName: bg.imageFileName) {
                ctx.setAlpha(bg.imageOpacity)
                // Aspect fill
                let imgSize = img.size
                if imgSize.width > 0 && imgSize.height > 0 {
                    let scale = max(rect.width / imgSize.width, rect.height / imgSize.height)
                    let drawW = imgSize.width * scale
                    let drawH = imgSize.height * scale
                    let drawRect = CGRect(
                        x: rect.midX - drawW / 2,
                        y: rect.midY - drawH / 2,
                        width: drawW,
                        height: drawH
                    )
                    if let cg = img.cgImage {
                        ctx.saveGState()
                        ctx.clip(to: rect)
                        ctx.translateBy(x: 0, y: rect.minY + rect.maxY)
                        ctx.scaleBy(x: 1, y: -1)
                        ctx.draw(cg, in: CGRect(x: drawRect.minX, y: rect.minY + rect.maxY - drawRect.maxY, width: drawRect.width, height: drawRect.height))
                        ctx.restoreGState()
                    }
                }
            }
        }
        ctx.restoreGState()
    }

    // MARK: - Grid & Guides

    private static func drawGrid(in ctx: CGContext, rect: CGRect, appearance: AppearanceSettings, zoom: Double) {
        let step = max(16, appearance.gridSpacing)
        ctx.saveGState()
        ctx.clip(to: rect)
        let color = appearance.gridColor.cgColor

        switch appearance.gridStyle {
        case .off:
            break
        case .lines:
            ctx.setStrokeColor(color)
            ctx.setLineWidth(max(0.5, 1.0 / max(0.25, zoom)))
            ctx.beginPath()
            var x = rect.minX
            while x <= rect.maxX {
                ctx.move(to: CGPoint(x: x, y: rect.minY))
                ctx.addLine(to: CGPoint(x: x, y: rect.maxY))
                x += step
            }
            var y = rect.minY
            while y <= rect.maxY {
                ctx.move(to: CGPoint(x: rect.minX, y: y))
                ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
                y += step
            }
            ctx.strokePath()
        case .dots:
            ctx.setFillColor(color)
            let r = max(1.2, 2.2 / max(0.3, zoom))
            var x = rect.minX
            while x <= rect.maxX {
                var y = rect.minY
                while y <= rect.maxY {
                    ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                    y += step
                }
                x += step
            }
        }
        ctx.restoreGState()
    }

    private static func drawGuides(in ctx: CGContext, rect: CGRect, appearance: AppearanceSettings, zoom: Double) {
        ctx.saveGState()
        ctx.setStrokeColor(appearance.activeAccent.withAlpha(0.28).cgColor)
        ctx.setLineWidth(max(0.75, 1.0 / max(0.25, zoom)))
        ctx.setLineDash(phase: 0, lengths: [6 / max(0.3, zoom), 6 / max(0.3, zoom)])

        // Center crosshair
        ctx.beginPath()
        ctx.move(to: CGPoint(x: rect.midX, y: rect.minY))
        ctx.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        ctx.move(to: CGPoint(x: rect.minX, y: rect.midY))
        ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        ctx.strokePath()

        // Rule of thirds safe area
        let safe = rect.insetBy(dx: rect.width * 0.08, dy: rect.height * 0.08)
        ctx.setStrokeColor(appearance.activeAccent.withAlpha(0.18).cgColor)
        ctx.stroke(safe)
        ctx.restoreGState()
    }

    // MARK: - Scene Items & Shapes

    private static func drawSceneItems(
        in ctx: CGContext,
        items: [SceneItem],
        frame: AnimationFrame,
        precomputed: [UUID: [UUID: ComputedBoneTransform]]? = nil,
        tint: CodableColor? = nil,
        opacityMultiplier: Double = 1.0
    ) {
        let transforms = precomputed ?? AnimationEngine.computeAllTransforms(items: items, frame: frame)

        // Flatten visible bones sorted by combinedZ
        var drawList: [ComputedBoneTransform] = []
        for item in items where item.isVisible {
            guard let btMap = transforms[item.id] else { continue }
            for bone in item.bones where !bone.shapes.isEmpty {
                if let bt = btMap[bone.id] {
                    drawList.append(bt)
                }
            }
        }
        drawList.sort { $0.combinedZ < $1.combinedZ }

        for bt in drawList {
            let alpha = max(0, min(1, bt.worldOpacity * opacityMultiplier))
            if alpha <= 0.005 { continue }

            ctx.saveGState()
            ctx.concatenate(bt.transform)
            ctx.setAlpha(alpha)
            for shape in bt.bone.shapes {
                drawShape(in: ctx, shape: shape, tint: tint)
            }
            ctx.restoreGState()
        }
    }

    private static func drawShape(in ctx: CGContext, shape: PrimitiveShape, tint: CodableColor?) {
        let fill = tint ?? shape.fillColor
        let stroke = tint ?? shape.strokeColor

        ctx.saveGState()
        ctx.setAlpha(ctx.alpha * CGFloat(shape.localOpacity))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        switch shape.kind {
        case .line, .capsule:
            let p1 = shape.start.cgPoint
            let p2 = shape.end.cgPoint
            ctx.setStrokeColor((shape.hasStroke ? stroke : fill).cgColor)
            ctx.setLineWidth(CGFloat(max(1, shape.strokeWidth)))
            ctx.beginPath()
            ctx.move(to: p1)
            ctx.addLine(to: p2)
            ctx.strokePath()

        case .circle:
            let r = CGRect(
                x: shape.start.x - shape.size.x / 2.0,
                y: shape.start.y - shape.size.y / 2.0,
                width: shape.size.x,
                height: shape.size.y
            )
            if shape.hasFill {
                ctx.setFillColor(fill.cgColor)
                ctx.fillEllipse(in: r)
            }
            if shape.hasStroke {
                ctx.setStrokeColor(stroke.cgColor)
                ctx.setLineWidth(CGFloat(max(1, shape.strokeWidth)))
                ctx.strokeEllipse(in: r)
            }

        case .rect:
            let r = CGRect(
                x: shape.start.x - shape.size.x / 2.0,
                y: shape.start.y - shape.size.y / 2.0,
                width: shape.size.x,
                height: shape.size.y
            )
            let path = UIBezierPath(roundedRect: r, cornerRadius: CGFloat(max(0, shape.cornerRadius))).cgPath
            if shape.hasFill {
                ctx.setFillColor(fill.cgColor)
                ctx.addPath(path)
                ctx.fillPath()
            }
            if shape.hasStroke {
                ctx.setStrokeColor(stroke.cgColor)
                ctx.setLineWidth(CGFloat(max(1, shape.strokeWidth)))
                ctx.addPath(path)
                ctx.strokePath()
            }

        case .polygon:
            guard shape.points.count >= 2 else { break }
            ctx.beginPath()
            ctx.move(to: shape.points[0].cgPoint)
            for p in shape.points.dropFirst() {
                ctx.addLine(to: p.cgPoint)
            }
            ctx.closePath()
            if shape.hasFill {
                ctx.setFillColor(fill.cgColor)
                ctx.fillPath()
            }
            if shape.hasStroke {
                ctx.beginPath()
                ctx.move(to: shape.points[0].cgPoint)
                for p in shape.points.dropFirst() { ctx.addLine(to: p.cgPoint) }
                ctx.closePath()
                ctx.setStrokeColor(stroke.cgColor)
                ctx.setLineWidth(CGFloat(max(1, shape.strokeWidth)))
                ctx.strokePath()
            }

        case .spritePNG:
            if let img = MediaStorage.shared.loadImage(fileName: shape.imageFileName),
               let cg = img.cgImage {
                let r = CGRect(
                    x: shape.start.x - shape.size.x / 2.0,
                    y: shape.start.y - shape.size.y / 2.0,
                    width: shape.size.x,
                    height: shape.size.y
                )
                ctx.saveGState()
                ctx.translateBy(x: 0, y: r.minY + r.maxY)
                ctx.scaleBy(x: 1, y: -1)
                ctx.draw(cg, in: r)
                ctx.restoreGState()
            }
        }

        ctx.restoreGState()
    }

    // MARK: - Text Bubbles

    private static func drawTextBubble(
        in ctx: CGContext,
        bubble: TextBubble,
        isSelected: Bool,
        accent: CodableColor
    ) {
        ctx.saveGState()
        ctx.translateBy(x: bubble.position.x, y: bubble.position.y)
        ctx.rotate(by: bubble.rotation)
        ctx.scaleBy(x: bubble.scale, y: bubble.scale)
        ctx.setAlpha(CGFloat(bubble.opacity))

        let font = UIFont.systemFont(ofSize: CGFloat(max(10, bubble.fontSize)), weight: bubble.style == .shout ? .black : .bold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: bubble.textColor.uiColor
        ]
        let nsText = bubble.text as NSString
        let textSize = nsText.boundingRect(
            with: CGSize(width: 360, height: 260),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attrs,
            context: nil
        ).size

        let padX: CGFloat = 18
        let padY: CGFloat = 12
        let box = CGRect(
            x: -textSize.width / 2 - padX,
            y: -textSize.height / 2 - padY,
            width: max(60, textSize.width + padX * 2),
            height: max(36, textSize.height + padY * 2)
        )

        if bubble.style == .speech || bubble.style == .thought {
            // Tail triangle
            if bubble.style == .speech {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: -10, y: box.maxY - 2))
                ctx.addLine(to: CGPoint(x: bubble.tailDirection.x, y: box.maxY + max(14, bubble.tailDirection.y * 0.55)))
                ctx.addLine(to: CGPoint(x: 10, y: box.maxY - 2))
                ctx.closePath()
                ctx.setFillColor(bubble.backgroundColor.cgColor)
                ctx.fillPath()
                ctx.setStrokeColor(bubble.borderColor.cgColor)
                ctx.setLineWidth(3)
                ctx.strokePath()
            } else {
                // Thought dots
                ctx.setFillColor(bubble.backgroundColor.cgColor)
                ctx.setStrokeColor(bubble.borderColor.cgColor)
                ctx.setLineWidth(2)
                for (dx, dy, r) in [(-8.0, 12.0, 7.0), (-16.0, 26.0, 4.5)] {
                    let dr = CGRect(x: dx - r, y: box.maxY + dy - r, width: r * 2, height: r * 2)
                    ctx.fillEllipse(in: dr)
                    ctx.strokeEllipse(in: dr)
                }
            }
        }

        let radius: CGFloat = (bubble.style == .subtitle) ? 8 : (bubble.style == .shout ? 4 : 20)
        let path = UIBezierPath(roundedRect: box, cornerRadius: radius).cgPath
        ctx.setFillColor(bubble.backgroundColor.cgColor)
        ctx.addPath(path)
        ctx.fillPath()

        if bubble.style != .subtitle {
            ctx.setStrokeColor((isSelected ? accent : bubble.borderColor).cgColor)
            ctx.setLineWidth(isSelected ? 4.0 : 3.0)
            ctx.addPath(path)
            ctx.strokePath()
        } else if isSelected {
            ctx.setStrokeColor(accent.cgColor)
            ctx.setLineWidth(2.5)
            ctx.addPath(path)
            ctx.strokePath()
        }

        UIGraphicsPushContext(ctx)
        nsText.draw(
            in: CGRect(x: -textSize.width / 2, y: -textSize.height / 2, width: textSize.width + 2, height: textSize.height + 2),
            withAttributes: attrs
        )
        UIGraphicsPopContext()
        ctx.restoreGState()
    }

    // MARK: - Rig Overlay (DC2 colored pivot dots)

    private static func drawRigOverlay(
        in ctx: CGContext,
        items: [SceneItem],
        transforms: [UUID: [UUID: ComputedBoneTransform]],
        appearance: AppearanceSettings,
        selectedItemID: UUID?,
        selectedBoneID: UUID?,
        zoom: Double
    ) {
        let invZoom = 1.0 / max(0.35, min(3.5, zoom))
        let baseRadius = appearance.pivotRadius * invZoom

        for item in items where item.isVisible {
            guard let btMap = transforms[item.id] else { continue }
            let isItemSelected = (item.id == selectedItemID)

            // Draw thin bone link lines for selected item or subtle hint for others
            ctx.saveGState()
            ctx.setLineWidth(max(1.0, (isItemSelected ? 2.0 : 1.0) * invZoom))
            ctx.setStrokeColor(
                (isItemSelected ? appearance.activeAccent.withAlpha(0.75) : appearance.pivotBoneColor.withAlpha(0.28)).cgColor
            )
            for bone in item.bones where bone.length > 4 {
                guard let bt = btMap[bone.id] else { continue }
                ctx.beginPath()
                ctx.move(to: bt.worldStart.cgPoint)
                ctx.addLine(to: bt.worldEnd.cgPoint)
                ctx.strokePath()
            }
            ctx.restoreGState()

            // Draw pivot dots (colored circles on joints — classic Drawing Cartoons 2 UX!)
            for bone in item.bones {
                guard let bt = btMap[bone.id] else { continue }
                let isSelected = isItemSelected && (bone.id == selectedBoneID)
                let color: CodableColor
                if isSelected {
                    color = appearance.pivotSelectedColor
                } else if bone.isRoot {
                    color = appearance.pivotRootColor
                } else if bone.supportsIK && item.ikEnabled {
                    color = appearance.pivotIKColor
                } else {
                    color = appearance.pivotBoneColor
                }

                let r = (bone.isRoot ? baseRadius * 1.18 : (isSelected ? baseRadius * 1.25 : baseRadius * 0.92))
                drawPivotDot(in: ctx, at: bt.worldStart.cgPoint, radius: r, color: color, highlighted: isSelected, invZoom: invZoom)

                // Draw end effector handle for IK limbs when item is selected
                if bone.supportsIK && item.ikEnabled && isItemSelected {
                    drawPivotDot(
                        in: ctx,
                        at: bt.worldEnd.cgPoint,
                        radius: baseRadius * 0.72,
                        color: appearance.pivotIKColor,
                        highlighted: false,
                        invZoom: invZoom
                    )
                }
            }
        }
    }

    private static func drawPivotDot(
        in ctx: CGContext,
        at point: CGPoint,
        radius: Double,
        color: CodableColor,
        highlighted: Bool,
        invZoom: Double
    ) {
        let rect = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
        ctx.saveGState()
        if highlighted {
            ctx.setFillColor(color.withAlpha(0.28).cgColor)
            let halo = rect.insetBy(dx: -radius * 0.5, dy: -radius * 0.5)
            ctx.fillEllipse(in: halo)
        }
        ctx.setFillColor(color.withAlpha(0.92).cgColor)
        ctx.fillEllipse(in: rect)
        ctx.setStrokeColor(UIColor.white.cgColor)
        ctx.setLineWidth(max(1.2, 2.0 * invZoom))
        ctx.strokeEllipse(in: rect)
        ctx.restoreGState()
    }
}
