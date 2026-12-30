import SwiftUI

public struct SceneSettingsSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        NavigationStack {
            Form {
                Section("Анимация и скорость") {
                    Stepper("FPS: \(viewModel.project.fps)", value: $viewModel.project.fps, in: 1...60)
                        .onChange(of: viewModel.project.fps) { _ in viewModel.markDirty(refreshThumbnail: false) }
                    Toggle("Плавный твининг (интерполяция)", isOn: $viewModel.project.tweenEnabled)
                        .onChange(of: viewModel.project.tweenEnabled) { _ in viewModel.markDirty(refreshThumbnail: false) }
                    if viewModel.project.tweenEnabled {
                        Stepper("Шагов сглаживания: \(viewModel.project.tweenSteps)", value: $viewModel.project.tweenSteps, in: 1...6)
                            .onChange(of: viewModel.project.tweenSteps) { _ in viewModel.markDirty(refreshThumbnail: false) }
                    }
                    Toggle("Зациклить воспроизведение", isOn: $viewModel.project.loopPlayback)
                }

                Section("Onion Skin (просвет кадров)") {
                    Toggle("Включить Onion Skin", isOn: $viewModel.project.onionSkinEnabled)
                    if viewModel.project.onionSkinEnabled {
                        Stepper("Предыдущих кадров: \(viewModel.project.onionSkinPrevCount)", value: $viewModel.project.onionSkinPrevCount, in: 1...3)
                        Stepper("Следующих кадров: \(viewModel.project.onionSkinNextCount)", value: $viewModel.project.onionSkinNextCount, in: 1...3)
                    }
                }

                Section("Камера на текущем кадре") {
                    let frameIdx = viewModel.currentFrameIndex
                    VStack(alignment: .leading) {
                        Text("Тряска камеры (Shake): \(Int(viewModel.project.frames[frameIdx].camera.shakeIntensity)) px").font(.caption)
                        Slider(value: $viewModel.project.frames[frameIdx].camera.shakeIntensity, in: 0...40)
                    }
                    Picker("Сглаживание камеры", selection: $viewModel.project.frames[frameIdx].camera.easing) {
                        ForEach(CameraEasing.allCases) { e in
                            Text(e.displayName).tag(e)
                        }
                    }
                    HStack {
                        Button("Записать текущий вид") {
                            viewModel.applyCanvasCameraToCurrentFrame()
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Сбросить вид") {
                            viewModel.resetCanvasCamera()
                        }
                        .buttonStyle(.bordered)
                    }
                }

                Section("Размер холста") {
                    ForEach(CanvasPreset.all) { preset in
                        Button {
                            viewModel.project.canvasWidth = preset.width
                            viewModel.project.canvasHeight = preset.height
                            viewModel.regenerateAllThumbnails()
                            viewModel.markDirty()
                        } label: {
                            HStack {
                                Text(preset.label).foregroundColor(.primary)
                                Spacer()
                                if viewModel.project.canvasWidth == preset.width && viewModel.project.canvasHeight == preset.height {
                                    Image(systemName: "checkmark").foregroundColor(viewModel.appearance.activeAccent.color)
                                }
                            }
                        }
                    }
                }

                Section("Операции с кадрами") {
                    Button("Вставить пустой кадр после текущего") {
                        viewModel.insertBlankFrameAfterCurrent()
                        dismiss()
                    }
                    Button("Очистить текущий кадр", role: .destructive) {
                        viewModel.clearCurrentFrame()
                        dismiss()
                    }
                }

                Section {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            viewModel.activeSheet = .appearance
                        }
                    } label: {
                        Label("Настроить оформление и темы...", systemImage: "paintpalette.fill")
                    }
                }
            }
            .navigationTitle("Настройки сцены")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
