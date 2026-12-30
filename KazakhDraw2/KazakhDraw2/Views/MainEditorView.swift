import SwiftUI

/// Main landscape editor replicating Drawing Cartoons 2 ("Рисуем мультфильмы 2") muscle-memory layout:
/// - Large central working canvas
/// - Vertical toolbar (default Left, configurable Right or Floating) in exact familiar order:
///   Menu/Back, Add (sprite/item/text), Edit item/bone, Camera, Background, Scene Settings, Play/Pause
/// - Bottom frame strip timeline with thumbnails, large "+", duplicate/delete, counter, FPS/tweening
public struct MainEditorView: View {
    @StateObject private var vm = EditorViewModel()
    @GestureState private var dragFloatingOffset: CGSize = .zero

    public init() {}

    public var body: some View {
        let a = vm.appearance

        GeometryReader { geo in
            ZStack {
                a.palette.windowBg.color.ignoresSafeArea()

                // Central interactive canvas fills the workspace behind floating chrome
                EditorCanvasView(viewModel: vm)
                    .ignoresSafeArea()

                // Main HUD overlay
                VStack(spacing: 6) {
                    HStack(alignment: .center, spacing: 8) {
                        if a.toolbarPlacement == .left {
                            verticalToolbar(a)
                        }

                        // Open canvas space in center with lightweight top status bar
                        VStack {
                            topStatusStrip(a)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)

                        if a.toolbarPlacement == .right {
                            verticalToolbar(a)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 6)

                    // Bottom timeline strip (classic DC2 frame tape)
                    timelinePanel(a, maxWidth: geo.size.width - 16)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 6)
                }

                // Floating draggable toolbar mode (from Appearance settings)
                if a.toolbarPlacement == .floating {
                    verticalToolbar(a)
                        .offset(
                            x: vm.floatingToolbarOffset.width + dragFloatingOffset.width - geo.size.width * 0.42,
                            y: vm.floatingToolbarOffset.height + dragFloatingOffset.height - 30
                        )
                        .gesture(
                            DragGesture()
                                .updating($dragFloatingOffset) { val, state, _ in
                                    state = val.translation
                                }
                                .onEnded { val in
                                    vm.floatingToolbarOffset.width += val.translation.width
                                    vm.floatingToolbarOffset.height += val.translation.height
                                }
                        )
                }

                // Radial Context Menu orbiting selected object/bone
                if vm.showRadialMenu {
                    RadialContextMenu(viewModel: vm, anchor: vm.radialMenuAnchor)
                }

                // Toast banner
                if let msg = vm.toastMessage {
                    VStack {
                        Text(msg)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.black.opacity(0.78)))
                            .padding(.top, 52)
                        Spacer()
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .allowsHitTesting(false)
                }
            }
        }
        .preferredColorScheme(a.colorScheme)
        .sheet(item: $vm.activeSheet) { sheet in
            sheetView(for: sheet)
                .preferredColorScheme(vm.appearance.colorScheme)
        }
        .statusBarHidden(true)
    }

    // MARK: - Top Compact Status Bar (Undo/Redo, Mode Switch, Quick Menu, FPS Counter)

    private func topStatusStrip(_ a: AppearanceSettings) -> some View {
        HStack(spacing: 6) {
            // App badge / Project title
            HStack(spacing: 6) {
                Circle()
                    .fill(a.activeAccent.color)
                    .frame(width: 9, height: 9)
                Text(vm.project.title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(a.palette.textPrimary.color)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .styledPanel(a, radius: 10)

            // Quick Undo / Redo
            HStack(spacing: 4) {
                Button { vm.undo() } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(vm.canUndo ? a.palette.textPrimary.color : a.palette.textSecondary.color.opacity(0.4))
                        .frame(width: 30, height: 28)
                }
                .disabled(!vm.canUndo)

                Button { vm.redo() } label: {
                    Image(systemName: "arrow.uturn.forward")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(vm.canRedo ? a.palette.textPrimary.color : a.palette.textSecondary.color.opacity(0.4))
                        .frame(width: 30, height: 28)
                }
                .disabled(!vm.canRedo)
            }
            .padding(.horizontal, 4)
            .styledPanel(a, radius: 10)

            // Compact tool mode pills (Pose / Move / Scale / Camera)
            HStack(spacing: 2) {
                ForEach(EditorToolMode.allCases) { mode in
                    Button {
                        vm.toolMode = mode
                    } label: {
                        Text(mode.displayName)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(vm.toolMode == mode ? .white : a.palette.textPrimary.color)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(vm.toolMode == mode ? a.activeAccent.color : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .styledPanel(a, radius: 10)

            Spacer()

            // Quick action chips (Audio, Radial Menu, Appearance, Export)
            HStack(spacing: 5) {
                if vm.selectedItemID != nil || vm.selectedBubbleID != nil {
                    Button {
                        vm.radialMenuAnchor = CGPoint(x: 420, y: 190)
                        vm.showRadialMenu.toggle()
                    } label: {
                        Image(systemName: "circle.grid.cross")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(a.activeAccent.color)
                            .frame(width: 30, height: 28)
                    }
                }

                Button { vm.activeSheet = .audio } label: {
                    Image(systemName: "waveform")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(a.palette.textPrimary.color)
                        .frame(width: 30, height: 28)
                }

                Button { vm.activeSheet = .appearance } label: {
                    Image(systemName: "paintpalette")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(a.palette.textPrimary.color)
                        .frame(width: 30, height: 28)
                }

                Button { vm.activeSheet = .export } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(a.activeAccent.color)
                        .frame(width: 30, height: 28)
                }
            }
            .padding(.horizontal, 4)
            .styledPanel(a, radius: 10)

            if a.showFPSCounter {
                Text("\(vm.liveFPS) FPS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(a.activeAccent.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .styledPanel(a, radius: 8)
            }
        }
    }

    // MARK: - Vertical Toolbar (exact DC2 button order!)

    private func verticalToolbar(_ a: AppearanceSettings) -> some View {
        let s = CGFloat(max(38, min(62, a.toolbarButtonSize)))
        return ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 6) {
                // 1. Меню / Назад (Projects)
                ToolButton(icon: "line.3.horizontal", label: "Меню", appearance: a, size: s) {
                    vm.activeSheet = .projects
                }
                // 2. Добавить (спрайт/предмет/текст)
                ToolButton(icon: "plus.app", label: "Добавить", appearance: a, size: s) {
                    vm.activeSheet = .addItem
                }
                // 3. Редактировать предмет/кость
                ToolButton(
                    icon: "slider.horizontal.3",
                    label: "Кость",
                    isActive: vm.selectedItemID != nil && vm.activeSheet == nil && vm.showRadialMenu,
                    appearance: a,
                    size: s
                ) {
                    vm.activeSheet = .editBone
                }
                // 4. Камера
                ToolButton(
                    icon: "video",
                    label: "Камера",
                    isActive: vm.toolMode == .camera,
                    appearance: a,
                    size: s
                ) {
                    if vm.toolMode == .camera {
                        vm.applyCanvasCameraToCurrentFrame()
                    } else {
                        vm.toolMode = .camera
                        vm.canvasCamera = vm.currentFrame.camera
                        vm.showToast("Режим камеры: двигай/щипай, нажми ещё раз для записи ключа")
                    }
                }
                // 5. Фон
                ToolButton(icon: "photo", label: "Фон", appearance: a, size: s) {
                    vm.activeSheet = .background
                }
                // 6. Настройки сцены
                ToolButton(icon: "gearshape", label: "Сцена", appearance: a, size: s) {
                    vm.activeSheet = .sceneSettings
                }
                // 7. Воспроизведение / Пауза
                ToolButton(
                    icon: vm.isPlaying ? "stop" : "play",
                    label: vm.isPlaying ? "Стоп" : "Пуск",
                    isActive: vm.isPlaying,
                    appearance: a,
                    size: s
                ) {
                    vm.togglePlayback()
                }
            }
            .padding(6)
        }
        .styledPanel(a, radius: a.buttonCornerRadius(for: 44))
        .fixedSize(horizontal: true, vertical: false)
    }

    // MARK: - Bottom Timeline Strip (Thumbnails + Large "+" + Controls)

    private func timelinePanel(_ a: AppearanceSettings, maxWidth: CGFloat) -> some View {
        let h = CGFloat(max(70, min(124, a.timelineHeight)))
        let thumbH = max(44, h - 22)
        let thumbW = thumbH * 1.55

        return HStack(spacing: 8) {
            // Frame counter + FPS + Tween controls
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text("\(vm.currentFrameIndex + 1)/\(vm.project.frames.count)")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(a.palette.textPrimary.color)
                    Text("• \(vm.project.fps) FPS")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(a.activeAccent.color)
                }

                HStack(spacing: 4) {
                    // Onion skin toggle
                    Button {
                        vm.project.onionSkinEnabled.toggle()
                        vm.markDirty(refreshThumbnail: false)
                    } label: {
                        Image(systemName: "square.on.square")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(vm.project.onionSkinEnabled ? .white : a.palette.textSecondary.color)
                            .frame(width: 26, height: 22)
                            .background(RoundedRectangle(cornerRadius: 6).fill(vm.project.onionSkinEnabled ? a.activeAccent.color : Color.gray.opacity(0.25)))
                    }
                    .buttonStyle(.plain)

                    // Tweening toggle
                    Button {
                        vm.project.tweenEnabled.toggle()
                        vm.markDirty(refreshThumbnail: false)
                    } label: {
                        Text("Плавн.")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(vm.project.tweenEnabled ? .white : a.palette.textSecondary.color)
                            .padding(.horizontal, 6)
                            .frame(height: 22)
                            .background(RoundedRectangle(cornerRadius: 6).fill(vm.project.tweenEnabled ? a.activeAccent.color : Color.gray.opacity(0.25)))
                    }
                    .buttonStyle(.plain)

                    // Loop toggle
                    Button {
                        vm.project.loopPlayback.toggle()
                        vm.markDirty(refreshThumbnail: false)
                    } label: {
                        Image(systemName: "repeat")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(vm.project.loopPlayback ? .white : a.palette.textSecondary.color)
                            .frame(width: 24, height: 22)
                            .background(RoundedRectangle(cornerRadius: 6).fill(vm.project.loopPlayback ? a.activeAccent.color : Color.gray.opacity(0.25)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.leading, 8)

            // Frame Thumbnail Strip
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 6) {
                        ForEach(Array(vm.project.frames.enumerated()), id: \.element.id) { idx, frame in
                            let isCurrent = idx == vm.currentFrameIndex
                            ZStack(alignment: .bottomTrailing) {
                                if let img = vm.frameThumbnails[frame.id] {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: thumbW, height: thumbH)
                                        .clipped()
                                } else {
                                    Rectangle()
                                        .fill(Color.white.opacity(0.9))
                                        .frame(width: thumbW, height: thumbH)
                                }

                                // Frame index badge + camera key indicator
                                HStack(spacing: 3) {
                                    if frame.isCameraKeyframe {
                                        Image(systemName: "video.fill")
                                            .font(.system(size: 7))
                                            .foregroundColor(.yellow)
                                    }
                                    Text("\(idx + 1)")
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                }
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color.black.opacity(0.65)))
                                .padding(3)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(isCurrent ? a.activeAccent.color : a.palette.panelBorder.color.opacity(0.5), lineWidth: isCurrent ? 3 : 1)
                            )
                            .id(frame.id)
                            .onTapGesture {
                                vm.selectFrame(idx)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
                .onChange(of: vm.currentFrameIndex) { newIdx in
                    if newIdx >= 0 && newIdx < vm.project.frames.count {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(vm.project.frames[newIdx].id, anchor: .center)
                        }
                    }
                }
            }

            // Duplicate / Delete frame compact buttons
            VStack(spacing: 4) {
                Button { vm.duplicateCurrentFrame() } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(a.palette.textPrimary.color)
                        .frame(width: 34, height: (thumbH - 4) / 2)
                        .background(RoundedRectangle(cornerRadius: 7).fill(a.palette.textPrimary.color.opacity(0.10)))
                }
                .buttonStyle(.plain)

                Button { vm.deleteCurrentFrame() } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(a.palette.danger.color)
                        .frame(width: 34, height: (thumbH - 4) / 2)
                        .background(RoundedRectangle(cornerRadius: 7).fill(a.palette.danger.color.opacity(0.14)))
                }
                .buttonStyle(.plain)
            }

            // Classic large "+" Add Frame button!
            Button {
                vm.addNewFrameDuplicate()
            } label: {
                VStack(spacing: 1) {
                    Image(systemName: "plus")
                        .font(.system(size: 24, weight: .bold))
                    if a.showLabels {
                        Text("Кадр")
                            .font(.system(size: 9, weight: .bold))
                    }
                }
                .foregroundColor(.white)
                .frame(width: max(56, thumbH * 0.95), height: thumbH)
                .background(
                    RoundedRectangle(cornerRadius: a.buttonCornerRadius(for: thumbH), style: .continuous)
                        .fill(a.activeAccent.color)
                )
            }
            .buttonStyle(.plain)
            .padding(.trailing, 6)
        }
        .frame(maxWidth: maxWidth)
        .frame(height: h)
        .styledPanel(a, radius: a.buttonCornerRadius(for: 36))
    }

    // MARK: - Sheet Router

    @ViewBuilder
    private func sheetView(for sheet: ActiveSheet) -> some View {
        switch sheet {
        case .projects:
            ProjectsMenuSheet(viewModel: vm)
        case .addItem:
            AddItemSheet(viewModel: vm)
        case .editBone:
            EditBoneSheet(viewModel: vm)
        case .background:
            BackgroundSettingsSheet(viewModel: vm)
        case .sceneSettings:
            SceneSettingsSheet(viewModel: vm)
        case .appearance:
            AppearanceSettingsSheet(viewModel: vm)
        case .constructor:
            CharacterConstructorSheet(viewModel: vm)
        case .audio:
            AudioTrackSheet(viewModel: vm)
        case .export:
            ExportSheet(viewModel: vm)
        case .textBubble(let id):
            TextBubbleEditorSheet(viewModel: vm, bubbleID: id)
        case .attachBone:
            AttachBoneSheet(viewModel: vm)
        }
    }
}
