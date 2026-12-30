import SwiftUI

public struct ExportSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var format: ExportFormat = .mp4
    @State private var resolutionScale: Double = 1.0
    @State private var isExporting = false
    @State private var progress: Double = 0
    @State private var statusMessage: String?
    @State private var errorMessage: String?
    @State private var exportedURLs: [URL] = []
    @State private var showShare = false

    public var body: some View {
        NavigationStack {
            Form {
                Section("Формат экспорта") {
                    Picker("Формат", selection: $format) {
                        ForEach(ExportFormat.allCases) { f in
                            Text(f.rawValue).tag(f)
                        }
                    }
                    .pickerStyle(.segmented)

                    if format == .mp4 {
                        Picker("Разрешение", selection: $resolutionScale) {
                            Text("0.5× (Быстрый)").tag(0.5)
                            Text("1.0× (Оригинал)").tag(1.0)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section("Информация о ролике") {
                    let keyCount = viewModel.project.frames.count
                    let steps = viewModel.project.tweenEnabled ? max(1, viewModel.project.tweenSteps) : 1
                    let totalFrames = max(1, (keyCount - 1) * steps + 1)
                    let duration = Double(totalFrames) / Double(max(1, viewModel.project.fps * steps))
                    LabeledContent("Ключевых кадров", value: "\(keyCount)")
                    LabeledContent("Итого с твинингом", value: "\(totalFrames) кадр.")
                    LabeledContent("Длительность", value: String(format: "%.2f сек", duration))
                    LabeledContent("Размер", value: "\(Int(viewModel.project.canvasWidth * resolutionScale))×\(Int(viewModel.project.canvasHeight * resolutionScale))")
                }

                Section {
                    if isExporting {
                        VStack(spacing: 8) {
                            ProgressView(value: progress)
                            Text("Рендеринг: \(Int(progress * 100))%")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    } else {
                        Button {
                            startExport(saveToPhotos: true)
                        } label: {
                            Label(format == .pngSequence ? "Экспортировать PNG и поделиться" : "Сохранить в «Фото»", systemImage: "square.and.arrow.down.fill")
                                .font(.headline)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            startExport(saveToPhotos: false)
                        } label: {
                            Label("Поделиться (Share Sheet)", systemImage: "square.and.arrow.up")
                        }
                    }

                    if let status = statusMessage {
                        Label(status, systemImage: "checkmark.circle.fill")
                            .foregroundColor(.green)
                    }
                    if let err = errorMessage {
                        Label(err, systemImage: "exclamationmark.triangle.fill")
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Экспорт мультфильма")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                        .disabled(isExporting)
                }
            }
            .sheet(isPresented: $showShare) {
                ShareSheet(items: exportedURLs)
            }
        }
    }

    private func startExport(saveToPhotos: Bool) {
        viewModel.stopPlayback()
        isExporting = true
        progress = 0
        statusMessage = nil
        errorMessage = nil
        exportedURLs = []

        Task {
            do {
                switch format {
                case .mp4:
                    let url = try await ExportManager.shared.exportMP4(project: viewModel.project, scale: resolutionScale) { p in
                        self.progress = p
                    }
                    if saveToPhotos {
                        try await ExportManager.shared.saveVideoToPhotos(url: url)
                        statusMessage = "Видео MP4 сохранено в «Фото»!"
                    } else {
                        exportedURLs = [url]
                        showShare = true
                    }

                case .gif:
                    let url = try await ExportManager.shared.exportGIF(project: viewModel.project) { p in
                        self.progress = p
                    }
                    if saveToPhotos {
                        try await ExportManager.shared.saveImageToPhotos(url: url)
                        statusMessage = "GIF-анимация сохранена в «Фото»!"
                    } else {
                        exportedURLs = [url]
                        showShare = true
                    }

                case .pngSequence:
                    let urls = try await ExportManager.shared.exportPNGSequence(project: viewModel.project) { p in
                        self.progress = p
                    }
                    exportedURLs = urls
                    showShare = true
                    statusMessage = "Готово \(urls.count) PNG-кадров!"
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isExporting = false
        }
    }
}
