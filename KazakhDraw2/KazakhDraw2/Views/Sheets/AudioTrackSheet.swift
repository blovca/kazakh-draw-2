import SwiftUI
import UniformTypeIdentifiers

public struct AudioTrackSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showImporter = false

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        showImporter = true
                    } label: {
                        Label("Импортировать аудио (MP3 / M4A / WAV)", systemImage: "plus.circle.fill")
                            .font(.headline)
                    }
                    Text("Аудиодорожка привязывается к выбранному кадру и автоматически встраивается при экспорте в MP4.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("Дорожки проекта (\(viewModel.project.audioClips.count))") {
                    if viewModel.project.audioClips.isEmpty {
                        Text("Звуковых клипов пока нет.")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach($viewModel.project.audioClips) { $clip in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(clip.title).font(.headline)
                                    Spacer()
                                    Button {
                                        AudioManager.shared.previewClip(clip)
                                    } label: {
                                        Image(systemName: "play.circle.fill")
                                            .font(.title3)
                                    }
                                    .buttonStyle(.plain)

                                    Toggle("", isOn: Binding(
                                        get: { !clip.isMuted },
                                        set: { clip.isMuted = !$0; viewModel.markDirty(refreshThumbnail: false) }
                                    ))
                                    .labelsHidden()
                                }

                                Stepper("Начало на кадре: \(clip.startFrame + 1)", value: $clip.startFrame, in: 0...max(0, viewModel.project.frames.count - 1))
                                    .font(.caption)
                                    .onChange(of: clip.startFrame) { _ in viewModel.markDirty(refreshThumbnail: false) }

                                HStack {
                                    Text("Громкость: \(Int(clip.volume * 100))%").font(.caption)
                                    Slider(value: $clip.volume, in: 0...1)
                                        .onChange(of: clip.volume) { _ in viewModel.markDirty(refreshThumbnail: false) }
                                }
                                Text("Длительность: \(String(format: "%.1f", clip.durationSeconds)) сек")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                        .onDelete { offsets in
                            viewModel.project.audioClips.remove(atOffsets: offsets)
                            viewModel.markDirty(refreshThumbnail: false)
                        }
                    }
                }
            }
            .navigationTitle("Звуковая дорожка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") {
                        AudioManager.shared.stopAll()
                        dismiss()
                    }
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.audio, .mp3, .mpeg4Audio, .wav]
            ) { result in
                if case .success(let url) = result {
                    viewModel.addAudioClip(from: url)
                }
            }
        }
    }
}
