import SwiftUI

public struct TextBubbleEditorSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    let bubbleID: UUID?
    @Environment(\.dismiss) private var dismiss

    @State private var bubble = TextBubble()

    public init(viewModel: EditorViewModel, bubbleID: UUID?) {
        self.viewModel = viewModel
        self.bubbleID = bubbleID
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Текст") {
                    TextField("Введите текст...", text: $bubble.text, axis: .vertical)
                        .lineLimit(2...5)
                    Picker("Стиль", selection: $bubble.style) {
                        ForEach(TextBubbleStyle.allCases) { s in
                            Text(s.displayName).tag(s)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Оформление") {
                    VStack(alignment: .leading) {
                        Text("Размер шрифта: \(Int(bubble.fontSize))").font(.caption)
                        Slider(value: $bubble.fontSize, in: 12...64)
                    }
                    VStack(alignment: .leading) {
                        Text("Прозрачность: \(Int(bubble.opacity * 100))%").font(.caption)
                        Slider(value: $bubble.opacity, in: 0.1...1.0)
                    }
                    ColorPicker("Цвет текста", selection: Binding(
                        get: { bubble.textColor.color },
                        set: { bubble.textColor = CodableColor($0) }
                    ))
                    ColorPicker("Фон баббла", selection: Binding(
                        get: { bubble.backgroundColor.color },
                        set: { bubble.backgroundColor = CodableColor($0) }
                    ))
                    ColorPicker("Рамка", selection: Binding(
                        get: { bubble.borderColor.color },
                        set: { bubble.borderColor = CodableColor($0) }
                    ))
                }

                Section {
                    Button("Сохранить на кадр") {
                        viewModel.upsertTextBubble(bubble)
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .navigationTitle(bubbleID == nil ? "Новый текст / баббл" : "Редактировать текст")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Отмена") { dismiss() }
                }
            }
            .onAppear {
                if let id = bubbleID,
                   let existing = viewModel.currentFrame.textBubbles.first(where: { $0.id == id }) {
                    bubble = existing
                } else {
                    bubble = TextBubble(position: viewModel.canvasCamera.position + Vec2(0, -140))
                }
            }
        }
    }
}
