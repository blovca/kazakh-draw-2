import SwiftUI

public struct ProjectsMenuSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var newTitle: String = "Новый мультфильм"
    @State private var selectedPreset: CanvasPreset = CanvasPreset.all[0]
    @State private var showCreateForm = false

    public var body: some View {
        NavigationStack {
            List {
                Section("Текущий проект") {
                    TextField("Название проекта", text: $viewModel.project.title)
                        .onChange(of: viewModel.project.title) { _ in
                            viewModel.markDirty(refreshThumbnail: false)
                        }
                    HStack {
                        Button("Сохранить сейчас") {
                            viewModel.saveNow()
                        }
                        Spacer()
                        Text("\(viewModel.project.frames.count) кадр. • \(viewModel.project.fps) FPS")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Section("Инструменты") {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            viewModel.activeSheet = .appearance
                        }
                    } label: {
                        Label("Оформление и темы", systemImage: "paintpalette.fill")
                    }

                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            viewModel.activeSheet = .constructor
                        }
                    } label: {
                        Label("Конструктор персонажей и предметов", systemImage: "hammer.fill")
                    }

                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            viewModel.activeSheet = .audio
                        }
                    } label: {
                        Label("Звуковая дорожка (MP3/M4A/WAV)", systemImage: "waveform")
                    }

                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            viewModel.activeSheet = .export
                        }
                    } label: {
                        Label("Экспорт в MP4 / GIF / PNG", systemImage: "square.and.arrow.up.fill")
                    }
                }

                Section {
                    Button {
                        showCreateForm.toggle()
                    } label: {
                        Label("Создать новый проект", systemImage: "plus.circle.fill")
                            .font(.headline)
                    }

                    if showCreateForm {
                        TextField("Название", text: $newTitle)
                        Picker("Формат холста", selection: $selectedPreset.label) {
                            ForEach(CanvasPreset.all) { preset in
                                Text(preset.label).tag(preset.label)
                            }
                        }
                        Button("Создать") {
                            let preset = CanvasPreset.all.first(where: { $0.label == selectedPreset.label }) ?? CanvasPreset.all[0]
                            viewModel.createNewProject(title: newTitle.isEmpty ? "Без названия" : newTitle, preset: preset)
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }

                Section("Все проекты (SQLite)") {
                    ForEach(viewModel.projects) { proj in
                        Button {
                            viewModel.loadProject(proj)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(proj.title)
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                    Text("\(proj.frames.count) кадров • \(Int(proj.canvasWidth))×\(Int(proj.canvasHeight)) • \(proj.fps) FPS")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                if proj.id == viewModel.project.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(viewModel.appearance.activeAccent.color)
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            viewModel.deleteProject(viewModel.projects[idx])
                        }
                    }
                }
            }
            .navigationTitle("Kazakh Draw 2")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
