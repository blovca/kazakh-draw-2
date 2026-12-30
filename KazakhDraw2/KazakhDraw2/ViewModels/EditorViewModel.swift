import Foundation
import SwiftUI
import Combine

public enum EditorToolMode: String, CaseIterable, Identifiable {
    case pose = "pose"       // Drag joints / rotate / IK
    case move = "move"       // Move whole item / root bone
    case scale = "scale"     // Stretch / scale bone
    case camera = "camera"   // Adjust camera frame & shake

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .pose: return "Поза"
        case .move: return "Двигать"
        case .scale: return "Масштаб"
        case .camera: return "Камера"
        }
    }
}

public enum ActiveSheet: Identifiable {
    case projects
    case addItem
    case editBone
    case background
    case sceneSettings
    case appearance
    case constructor
    case audio
    case export
    case textBubble(UUID?)
    case attachBone

    public var id: String {
        switch self {
        case .projects: return "projects"
        case .addItem: return "addItem"
        case .editBone: return "editBone"
        case .background: return "background"
        case .sceneSettings: return "sceneSettings"
        case .appearance: return "appearance"
        case .constructor: return "constructor"
        case .audio: return "audio"
        case .export: return "export"
        case .textBubble(let id): return "bubble_\(id?.uuidString ?? "new")"
        case .attachBone: return "attachBone"
        }
    }
}

/// Primary MVVM ViewModel controlling the entire Kazakh Draw 2 animation editor.
@MainActor
public final class EditorViewModel: ObservableObject {
    // MARK: - Persistent State
    @Published public var project: CartoonProject
    @Published public var projects: [CartoonProject] = []
    @Published public var customLibrary: [LibraryItem] = []
    @Published public var appearance: AppearanceSettings {
        didSet { appearance.save() }
    }

    // MARK: - Editor Selection & Tools
    @Published public var currentFrameIndex: Int = 0
    @Published public var selectedItemID: UUID?
    @Published public var selectedBoneID: UUID?
    @Published public var selectedBubbleID: UUID?
    @Published public var toolMode: EditorToolMode = .pose
    @Published public var activeSheet: ActiveSheet?
    @Published public var showRadialMenu: Bool = false
    @Published public var radialMenuAnchor: CGPoint = CGPoint(x: 200, y: 200)
    @Published public var canvasCamera: CameraState = CameraState(zoom: 0.72)
    @Published public var toastMessage: String?

    // MARK: - Playback
    @Published public var isPlaying: Bool = false
    @Published public var liveFPS: Int = 60
    @Published public var playbackTimeSeconds: Double = 0
    private var playbackDisplayFrame: AnimationFrame?
    private var playbackStartDate: Date?
    private var lastTriggeredKeyFrame: Int = -1
    private var playbackTimer: Timer?
    private var saveWorkItem: DispatchWorkItem?

    // MARK: - Thumbnails & Undo/Redo
    @Published public var frameThumbnails: [UUID: UIImage] = [:]
    private var undoStack: [CartoonProject] = []
    private var redoStack: [CartoonProject] = []
    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    // MARK: - Floating Toolbar Drag Position
    @Published public var floatingToolbarOffset: CGSize = .zero

    public init() {
        self.appearance = AppearanceSettings.load()
        let savedProjects = DatabaseManager.shared.loadAllProjects()
        self.customLibrary = DatabaseManager.shared.loadCustomLibraryItems()

        if let first = savedProjects.first {
            self.projects = savedProjects
            self.project = first
        } else {
            let demo = StarterLibrary.makeDemoProject()
            DatabaseManager.shared.saveProject(demo)
            self.projects = [demo]
            self.project = demo
        }

        if let firstItem = project.items.last {
            self.selectedItemID = firstItem.id
            self.selectedBoneID = firstItem.rootBone?.id
        }
        regenerateAllThumbnails()
    }

    // MARK: - Convenience Accessors

    public var currentFrame: AnimationFrame {
        get {
            if isPlaying, let pb = playbackDisplayFrame { return pb }
            guard !project.frames.isEmpty else { return AnimationFrame() }
            let idx = max(0, min(project.frames.count - 1, currentFrameIndex))
            return project.frames[idx]
        }
        set {
            guard !project.frames.isEmpty else { return }
            let idx = max(0, min(project.frames.count - 1, currentFrameIndex))
            project.frames[idx] = newValue
            markDirty()
        }
    }

    public var selectedItem: SceneItem? {
        guard let id = selectedItemID else { return nil }
        return project.items.first(where: { $0.id == id })
    }

    public var selectedBone: BoneDefinition? {
        guard let item = selectedItem, let bid = selectedBoneID else { return nil }
        return item.bone(id: bid)
    }

    public var selectedBubble: TextBubble? {
        guard let id = selectedBubbleID else { return nil }
        return currentFrame.textBubbles.first(where: { $0.id == id })
    }

    public var allLibraryItems: [LibraryItem] {
        StarterLibrary.allBuiltIn + customLibrary
    }

    public var prevOnionFrames: [AnimationFrame] {
        guard project.onionSkinEnabled, !isPlaying else { return [] }
        var list: [AnimationFrame] = []
        for offset in 1...max(1, project.onionSkinPrevCount) {
            let idx = currentFrameIndex - offset
            if idx >= 0 && idx < project.frames.count {
                list.append(project.frames[idx])
            }
        }
        return list
    }

    public var nextOnionFrames: [AnimationFrame] {
        guard project.onionSkinEnabled, !isPlaying else { return [] }
        var list: [AnimationFrame] = []
        for offset in 1...max(1, project.onionSkinNextCount) {
            let idx = currentFrameIndex + offset
            if idx >= 0 && idx < project.frames.count {
                list.append(project.frames[idx])
            }
        }
        return list
    }

    // MARK: - Undo / Redo & Persistence

    public func pushUndoSnapshot() {
        undoStack.append(project)
        if undoStack.count > 40 {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
    }

    public func undo() {
        guard let prev = undoStack.popLast() else { return }
        redoStack.append(project)
        project = prev
        currentFrameIndex = max(0, min(project.frames.count - 1, currentFrameIndex))
        regenerateCurrentThumbnail()
        scheduleAutoSave()
        showToast("Отменено")
    }

    public func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(project)
        project = next
        currentFrameIndex = max(0, min(project.frames.count - 1, currentFrameIndex))
        regenerateCurrentThumbnail()
        scheduleAutoSave()
        showToast("Повторено")
    }

    public func markDirty(refreshThumbnail: Bool = true) {
        project.updatedAt = Date()
        if refreshThumbnail {
            regenerateCurrentThumbnail()
        }
        scheduleAutoSave()
    }

    private func scheduleAutoSave() {
        saveWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            DatabaseManager.shared.saveProject(self.project)
            if let idx = self.projects.firstIndex(where: { $0.id == self.project.id }) {
                self.projects[idx] = self.project
            } else {
                self.projects.insert(self.project, at: 0)
            }
        }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    public func saveNow() {
        saveWorkItem?.cancel()
        project.updatedAt = Date()
        DatabaseManager.shared.saveProject(project)
        if let idx = projects.firstIndex(where: { $0.id == project.id }) {
            projects[idx] = project
        } else {
            projects.insert(project, at: 0)
        }
        showToast("Проект сохранён")
    }

    public func showToast(_ text: String) {
        toastMessage = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            if self?.toastMessage == text { self?.toastMessage = nil }
        }
    }

    // MARK: - Project Management

    public func createNewProject(title: String = "Новый мультфильм", preset: CanvasPreset = CanvasPreset.all[0]) {
        saveNow()
        let newProj = CartoonProject(
            title: title,
            canvasWidth: preset.width,
            canvasHeight: preset.height,
            fps: 12,
            tweenEnabled: true,
            tweenSteps: 2,
            loopPlayback: true,
            onionSkinEnabled: true,
            background: SceneBackground(),
            items: [],
            frames: [AnimationFrame()]
        )
        project = newProj
        currentFrameIndex = 0
        selectedItemID = nil
        selectedBoneID = nil
        selectedBubbleID = nil
        undoStack.removeAll()
        redoStack.removeAll()
        DatabaseManager.shared.saveProject(newProj)
        projects.insert(newProj, at: 0)
        regenerateAllThumbnails()
        showToast("Создан проект «\(title)»")
    }

    public func loadProject(_ target: CartoonProject) {
        stopPlayback()
        saveNow()
        project = target
        currentFrameIndex = 0
        selectedItemID = target.items.last?.id
        selectedBoneID = target.items.last?.rootBone?.id
        selectedBubbleID = nil
        undoStack.removeAll()
        redoStack.removeAll()
        canvasCamera = target.frames.first?.camera ?? CameraState(zoom: 0.72)
        regenerateAllThumbnails()
    }

    public func deleteProject(_ target: CartoonProject) {
        DatabaseManager.shared.deleteProject(id: target.id)
        projects.removeAll(where: { $0.id == target.id })
        if project.id == target.id {
            if let next = projects.first {
                loadProject(next)
            } else {
                createNewProject()
            }
        }
    }

    // MARK: - Frame & Timeline Operations

    public func selectFrame(_ index: Int) {
        stopPlayback()
        guard index >= 0 && index < project.frames.count else { return }
        currentFrameIndex = index
        if toolMode == .camera {
            canvasCamera = project.frames[index].camera
        }
    }

    public func addNewFrameDuplicate() {
        stopPlayback()
        pushUndoSnapshot()
        let copy = currentFrame.duplicate()
        let insertAt = min(project.frames.count, currentFrameIndex + 1)
        project.frames.insert(copy, at: insertAt)
        currentFrameIndex = insertAt
        markDirty(refreshThumbnail: false)
        regenerateThumbnail(for: copy)
        showToast("Кадр \(insertAt + 1) добавлен")
    }

    public func insertBlankFrameAfterCurrent() {
        stopPlayback()
        pushUndoSnapshot()
        let blank = AnimationFrame()
        let insertAt = min(project.frames.count, currentFrameIndex + 1)
        project.frames.insert(blank, at: insertAt)
        currentFrameIndex = insertAt
        markDirty(refreshThumbnail: false)
        regenerateThumbnail(for: blank)
        showToast("Пустой кадр вставлен")
    }

    public func duplicateCurrentFrame() {
        addNewFrameDuplicate()
    }

    public func deleteCurrentFrame() {
        stopPlayback()
        guard project.frames.count > 1 else {
            showToast("Нельзя удалить последний кадр")
            return
        }
        pushUndoSnapshot()
        let removed = project.frames.remove(at: currentFrameIndex)
        frameThumbnails.removeValue(forKey: removed.id)
        currentFrameIndex = max(0, min(project.frames.count - 1, currentFrameIndex))
        markDirty(refreshThumbnail: false)
        showToast("Кадр удалён")
    }

    public func clearCurrentFrame() {
        stopPlayback()
        pushUndoSnapshot()
        project.frames[currentFrameIndex] = AnimationFrame()
        markDirty()
        showToast("Кадр очищен")
    }

    // MARK: - Playback (60 FPS Smooth Tweening + Camera Shake + Audio Sync)

    public func togglePlayback() {
        if isPlaying {
            stopPlayback()
        } else {
            startPlayback()
        }
    }

    public func startPlayback() {
        guard project.frames.count >= 1 else { return }
        showRadialMenu = false
        isPlaying = true
        playbackStartDate = Date()
        playbackTimeSeconds = 0
        lastTriggeredKeyFrame = -1

        AudioManager.shared.stopAll()
        AudioManager.shared.triggerClips(startingAtFrame: currentFrameIndex, clips: project.audioClips)

        let startKey = currentFrameIndex
        let fps = Double(max(1, project.fps))
        let totalKeys = project.frames.count

        playbackTimer?.invalidate()
        playbackTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickPlayback(startKey: startKey, fps: fps, totalKeys: totalKeys)
            }
        }
    }

    private func tickPlayback(startKey: Int, fps: Double, totalKeys: Int) {
        guard isPlaying, let startDate = playbackStartDate else { return }
        let elapsed = Date().timeIntervalSince(startDate)
        playbackTimeSeconds = elapsed

        if totalKeys <= 1 {
            playbackDisplayFrame = project.frames.first
            return
        }

        let rawKeyPos = Double(startKey) + elapsed * fps
        let span = Double(totalKeys - 1)

        if !project.loopPlayback && rawKeyPos >= span {
            stopPlayback()
            currentFrameIndex = totalKeys - 1
            return
        }

        let loopedPos = project.loopPlayback ? rawKeyPos.truncatingRemainder(dividingBy: Double(totalKeys)) : min(span, rawKeyPos)
        let keyIdx = min(totalKeys - 1, max(0, Int(floor(loopedPos))))
        let frac = project.tweenEnabled ? (loopedPos - floor(loopedPos)) : 0

        if keyIdx != lastTriggeredKeyFrame {
            if keyIdx == 0 && lastTriggeredKeyFrame > 0 {
                AudioManager.shared.stopAll()
            }
            AudioManager.shared.triggerClips(startingAtFrame: keyIdx, clips: project.audioClips)
            lastTriggeredKeyFrame = keyIdx
            currentFrameIndex = keyIdx
        }

        playbackDisplayFrame = AnimationEngine.sampleFrame(project: project, keyIndex: keyIdx, t: frac)
    }

    public func stopPlayback() {
        isPlaying = false
        playbackTimer?.invalidate()
        playbackTimer = nil
        playbackDisplayFrame = nil
        AudioManager.shared.stopAll()
    }

    // MARK: - Items & Library

    public func addItem(from template: LibraryItem) {
        pushUndoSnapshot()
        let nextZ = (project.items.map(\.zIndex).max() ?? -1) + 1
        let instance = template.instantiate(zIndex: nextZ)
        project.items.append(instance)

        // Position at center of current camera view
        if let rootID = instance.rootBone?.id {
            let offset = Vec2(canvasCamera.position.x, canvasCamera.position.y)
            project.frames[currentFrameIndex].itemPoses[instance.id] = [rootID: BonePose(offset: offset)]
        }
        selectedItemID = instance.id
        selectedBoneID = instance.rootBone?.id
        selectedBubbleID = nil
        markDirty()
        showToast("Добавлено: \(instance.name)")
    }

    public func addSpritePNG(image: UIImage, name: String) {
        guard let fileName = MediaStorage.shared.savePNG(image: image, preferredName: name) else {
            showToast("Не удалось сохранить PNG")
            return
        }
        let maxDim: Double = 180
        let aspect = Double(image.size.height / max(1, image.size.width))
        let w = maxDim
        let h = max(40, min(320, maxDim * aspect))

        let rootID = UUID()
        let spriteShape = PrimitiveShape(
            kind: .spritePNG,
            start: .zero,
            size: Vec2(w, h),
            hasFill: false,
            hasStroke: false,
            imageFileName: fileName
        )
        let bone = BoneDefinition(id: rootID, name: name, parentID: nil, length: h * 0.5, shapes: [spriteShape])
        let libItem = LibraryItem(name: name, category: .sprite, description: "Импортированный PNG-спрайт", isBuiltIn: false, bones: [bone])
        DatabaseManager.shared.saveLibraryItem(libItem)
        customLibrary.insert(libItem, at: 0)
        addItem(from: libItem)
    }

    public func saveCustomLibraryItem(_ item: LibraryItem, alsoAddToScene: Bool = true) {
        DatabaseManager.shared.saveLibraryItem(item)
        if let idx = customLibrary.firstIndex(where: { $0.id == item.id }) {
            customLibrary[idx] = item
        } else {
            customLibrary.insert(item, at: 0)
        }
        if alsoAddToScene {
            addItem(from: item)
        } else {
            showToast("Сохранено в библиотеку")
        }
    }

    public func deleteCustomLibraryItem(_ item: LibraryItem) {
        DatabaseManager.shared.deleteLibraryItem(id: item.id)
        customLibrary.removeAll(where: { $0.id == item.id })
    }

    // MARK: - Selected Object / Bone Actions (Radial Context Menu)

    public func flipSelectedItemHorizontal() {
        guard let itemID = selectedItemID else { return }
        pushUndoSnapshot()
        let cur = currentFrame.itemFlipX[itemID] ?? false
        project.frames[currentFrameIndex].itemFlipX[itemID] = !cur
        markDirty()
        showToast("Отражено по горизонтали")
    }

    public func moveSelectedItemLayer(up: Bool) {
        guard let itemID = selectedItemID,
              let idx = project.items.firstIndex(where: { $0.id == itemID }) else { return }
        pushUndoSnapshot()
        if up {
            project.items[idx].zIndex += 1
            showToast("Слой выше (Z: \(project.items[idx].zIndex))")
        } else {
            project.items[idx].zIndex -= 1
            showToast("Слой ниже (Z: \(project.items[idx].zIndex))")
        }
        project.items.sort { $0.zIndex < $1.zIndex }
        markDirty()
    }

    public func duplicateSelectedItem() {
        guard let item = selectedItem else { return }
        let lib = LibraryItem.from(sceneItem: item, description: "Дубликат")
        addItem(from: lib)
    }

    public func deleteSelected() {
        if let bubbleID = selectedBubbleID {
            pushUndoSnapshot()
            project.frames[currentFrameIndex].textBubbles.removeAll(where: { $0.id == bubbleID })
            selectedBubbleID = nil
            showRadialMenu = false
            markDirty()
            showToast("Текст удалён")
            return
        }
        guard let itemID = selectedItemID else { return }
        pushUndoSnapshot()
        project.items.removeAll(where: { $0.id == itemID })
        for i in 0..<project.frames.count {
            project.frames[i].itemPoses.removeValue(forKey: itemID)
            project.frames[i].itemOpacities.removeValue(forKey: itemID)
            project.frames[i].itemFlipX.removeValue(forKey: itemID)
        }
        selectedItemID = project.items.last?.id
        selectedBoneID = project.items.last?.rootBone?.id
        showRadialMenu = false
        markDirty()
        showToast("Объект удалён")
    }

    public func setSelectedOpacity(_ opacity: Double) {
        if let bubbleID = selectedBubbleID,
           let idx = project.frames[currentFrameIndex].textBubbles.firstIndex(where: { $0.id == bubbleID }) {
            project.frames[currentFrameIndex].textBubbles[idx].opacity = max(0, min(1, opacity))
            markDirty()
            return
        }
        guard let itemID = selectedItemID else { return }
        project.frames[currentFrameIndex].itemOpacities[itemID] = max(0, min(1, opacity))
        markDirty()
    }

    public func setSelectedScale(x: Double, y: Double) {
        if let bubbleID = selectedBubbleID,
           let idx = project.frames[currentFrameIndex].textBubbles.firstIndex(where: { $0.id == bubbleID }) {
            project.frames[currentFrameIndex].textBubbles[idx].scale = max(0.2, min(4.0, x))
            markDirty()
            return
        }
        guard let itemID = selectedItemID, let boneID = selectedBoneID else { return }
        var pose = project.frames[currentFrameIndex].itemPoses[itemID]?[boneID] ?? BonePose()
        pose.scaleX = max(0.2, min(4.0, x))
        pose.scaleY = max(0.2, min(4.0, y))
        project.frames[currentFrameIndex].itemPoses[itemID, default: [:]][boneID] = pose
        markDirty()
    }

    public func setSelectedRotation(angle: Double) {
        if let bubbleID = selectedBubbleID,
           let idx = project.frames[currentFrameIndex].textBubbles.firstIndex(where: { $0.id == bubbleID }) {
            project.frames[currentFrameIndex].textBubbles[idx].rotation = angle
            markDirty()
            return
        }
        guard let itemID = selectedItemID, let boneID = selectedBoneID else { return }
        var pose = project.frames[currentFrameIndex].itemPoses[itemID]?[boneID] ?? BonePose()
        pose.angle = angle
        project.frames[currentFrameIndex].itemPoses[itemID, default: [:]][boneID] = pose
        markDirty()
    }

    public func attachSelectedItem(to targetItemID: UUID?, targetBoneID: UUID?) {
        guard let itemID = selectedItemID,
              let idx = project.items.firstIndex(where: { $0.id == itemID }) else { return }
        pushUndoSnapshot()
        if let tid = targetItemID, let bid = targetBoneID, tid != itemID {
            project.items[idx].attachment = BoneAttachment(targetItemID: tid, targetBoneID: bid, localOffset: .zero)
            // Reset root offset so it snaps right onto the bone joint!
            if let rootID = project.items[idx].rootBone?.id {
                var pose = project.frames[currentFrameIndex].itemPoses[itemID]?[rootID] ?? BonePose()
                pose.offset = .zero
                project.frames[currentFrameIndex].itemPoses[itemID, default: [:]][rootID] = pose
            }
            showToast("Привязано к кости!")
        } else {
            project.items[idx].attachment = nil
            showToast("Привязка снята")
        }
        markDirty()
    }

    public func saveSelectedItemToLibrary() {
        guard let item = selectedItem else { return }
        let lib = LibraryItem.from(sceneItem: item)
        saveCustomLibraryItem(lib, alsoAddToScene: false)
    }

    // MARK: - Text Bubbles

    public func upsertTextBubble(_ bubble: TextBubble) {
        pushUndoSnapshot()
        if let idx = project.frames[currentFrameIndex].textBubbles.firstIndex(where: { $0.id == bubble.id }) {
            project.frames[currentFrameIndex].textBubbles[idx] = bubble
        } else {
            project.frames[currentFrameIndex].textBubbles.append(bubble)
        }
        selectedBubbleID = bubble.id
        selectedItemID = nil
        selectedBoneID = nil
        markDirty()
        showToast("Текст сохранён")
    }

    // MARK: - Camera Keyframes

    public func applyCanvasCameraToCurrentFrame() {
        pushUndoSnapshot()
        project.frames[currentFrameIndex].camera = canvasCamera
        project.frames[currentFrameIndex].isCameraKeyframe = true
        markDirty()
        showToast("Ключевой кадр камеры записан")
    }

    public func resetCanvasCamera() {
        canvasCamera = CameraState(position: .zero, zoom: 0.72, rotation: 0)
    }

    // MARK: - Audio Clips

    public func addAudioClip(from url: URL) {
        guard let imported = MediaStorage.shared.importAudio(from: url) else {
            showToast("Не удалось импортировать аудио")
            return
        }
        pushUndoSnapshot()
        let clip = AudioClip(
            title: imported.title,
            fileName: imported.fileName,
            startFrame: currentFrameIndex,
            durationSeconds: imported.duration
        )
        project.audioClips.append(clip)
        markDirty(refreshThumbnail: false)
        showToast("Аудио добавлено: \(clip.title)")
    }

    // MARK: - Thumbnails

    public func regenerateAllThumbnails() {
        for frame in project.frames {
            regenerateThumbnail(for: frame)
        }
    }

    public func regenerateCurrentThumbnail() {
        guard currentFrameIndex >= 0 && currentFrameIndex < project.frames.count else { return }
        regenerateThumbnail(for: project.frames[currentFrameIndex])
    }

    private func regenerateThumbnail(for frame: AnimationFrame) {
        let thumbSize = CGSize(width: 112, height: 63)
        var opts = FrameRenderer.RenderOptions()
        opts.showFrameBounds = false
        opts.showGrid = false
        opts.showGuides = false
        opts.showPivots = false
        opts.showOnionSkin = false
        opts.overrideCamera = frame.camera
        let img = FrameRenderer.renderToImage(project: project, frame: frame, size: thumbSize, options: opts)
        frameThumbnails[frame.id] = img
    }
}
