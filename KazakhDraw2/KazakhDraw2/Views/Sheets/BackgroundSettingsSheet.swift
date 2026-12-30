import SwiftUI
import PhotosUI

public struct BackgroundSettingsSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var photoItem: PhotosPickerItem?

    public var body: some View {
        NavigationStack {
            Form {
                Section("Режим фона") {
                    Picker("Тип", selection: $viewModel.project.background.mode) {
                        ForEach(BackgroundMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: viewModel.project.background.mode) { _ in viewModel.markDirty() }
                }

                switch viewModel.project.background.mode {
                case .solid:
                    Section("Цвет фона") {
                        ColorPicker(
                            "Цвет",
                            selection: Binding(
                                get: { viewModel.project.background.solidColor.color },
                                set: {
                                    viewModel.project.background.solidColor = CodableColor($0)
                                    viewModel.markDirty()
                                }
                            )
                        )
                        presetPalette { hex in
                            viewModel.project.background.solidColor = CodableColor(hex: hex)
                            viewModel.markDirty()
                        }
                    }

                case .gradient:
                    Section("Градиент") {
                        ColorPicker(
                            "Верх / Начало",
                            selection: Binding(
                                get: { viewModel.project.background.gradientStart.color },
                                set: {
                                    viewModel.project.background.gradientStart = CodableColor($0)
                                    viewModel.markDirty()
                                }
                            )
                        )
                        ColorPicker(
                            "Низ / Конец",
                            selection: Binding(
                                get: { viewModel.project.background.gradientEnd.color },
                                set: {
                                    viewModel.project.background.gradientEnd = CodableColor($0)
                                    viewModel.markDirty()
                                }
                            )
                        )
                        VStack(alignment: .leading) {
                            Text("Угол: \(Int(viewModel.project.background.gradientAngleDegrees))°").font(.caption)
                            Slider(value: $viewModel.project.background.gradientAngleDegrees, in: 0...360)
                                .onChange(of: viewModel.project.background.gradientAngleDegrees) { _ in viewModel.markDirty() }
                        }
                    }

                case .image:
                    Section("Фото из галереи") {
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("Выбрать фото из «Фото»", systemImage: "photo.on.rectangle.angled")
                        }
                        if viewModel.project.background.imageFileName != nil {
                            VStack(alignment: .leading) {
                                Text("Прозрачность: \(Int(viewModel.project.background.imageOpacity * 100))%").font(.caption)
                                Slider(value: $viewModel.project.background.imageOpacity, in: 0.1...1.0)
                                    .onChange(of: viewModel.project.background.imageOpacity) { _ in viewModel.markDirty() }
                            }
                            Button("Удалить фото фона", role: .destructive) {
                                viewModel.project.background.imageFileName = nil
                                viewModel.project.background.mode = .solid
                                viewModel.markDirty()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Фон сцены")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                }
            }
            .onChange(of: photoItem) { item in
                guard let item = item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let name = MediaStorage.shared.saveImageData(data, fileExtension: "jpg") {
                        await MainActor.run {
                            viewModel.project.background.imageFileName = name
                            viewModel.project.background.mode = .image
                            viewModel.markDirty()
                        }
                    }
                }
            }
        }
    }

    private func presetPalette(onPick: @escaping (String) -> Void) -> some View {
        let hexes = ["#FFFFFF", "#E0F2FE", "#FEF3C7", "#DCFCE7", "#1E293B", "#0F172A", "#00AFCA", "#FDE68A"]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(hexes, id: \.self) { hex in
                    Button { onPick(hex) } label: {
                        Circle()
                            .fill(CodableColor(hex: hex).color)
                            .frame(width: 30, height: 30)
                            .overlay(Circle().strokeBorder(Color.gray.opacity(0.45), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }
}
