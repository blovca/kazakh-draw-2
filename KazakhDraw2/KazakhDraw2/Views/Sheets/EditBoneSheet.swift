import SwiftUI

public struct EditBoneSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var angleDeg: Double = 0
    @State private var scaleX: Double = 1
    @State private var scaleY: Double = 1
    @State private var opacity: Double = 1

    public var body: some View {
        NavigationStack {
            Form {
                if let bub = viewModel.selectedBubble {
                    Section("Текстовый баббл") {
                        Text(bub.text).font(.headline)
                        Slider(value: $opacity, in: 0...1) {
                            Text("Прозрачность")
                        }
                        .onChange(of: opacity) { val in
                            viewModel.setSelectedOpacity(val)
                        }
                        Text("Прозрачность: \(Int(opacity * 100))%").font(.caption)

                        Button("Редактировать текст") {
                            let id = bub.id
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                viewModel.activeSheet = .textBubble(id)
                            }
                        }
                        Button("Удалить текст", role: .destructive) {
                            viewModel.deleteSelected()
                            dismiss()
                        }
                    }
                } else if let item = viewModel.selectedItem,
                          let itemIdx = viewModel.project.items.firstIndex(where: { $0.id == item.id }) {
                    Section("Объект: \(item.name)") {
                        TextField("Имя", text: $viewModel.project.items[itemIdx].name)
                        Toggle("Видимость", isOn: $viewModel.project.items[itemIdx].isVisible)
                            .onChange(of: viewModel.project.items[itemIdx].isVisible) { _ in viewModel.markDirty() }
                        Toggle("Обратная кинематика (IK)", isOn: $viewModel.project.items[itemIdx].ikEnabled)
                            .onChange(of: viewModel.project.items[itemIdx].ikEnabled) { _ in viewModel.markDirty() }

                        VStack(alignment: .leading) {
                            Text("Прозрачность объекта: \(Int(opacity * 100))%").font(.caption)
                            Slider(value: $opacity, in: 0...1)
                                .onChange(of: opacity) { viewModel.setSelectedOpacity($0) }
                        }

                        HStack {
                            Button("Отразить") { viewModel.flipSelectedItemHorizontal() }
                                .buttonStyle(.bordered)
                            Button("Слой ↑") { viewModel.moveSelectedItemLayer(up: true) }
                                .buttonStyle(.bordered)
                            Button("Слой ↓") { viewModel.moveSelectedItemLayer(up: false) }
                                .buttonStyle(.bordered)
                        }

                        Button("Привязать к другой кости...") {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                viewModel.activeSheet = .attachBone
                            }
                        }
                    }

                    if let bone = viewModel.selectedBone {
                        Section("Кость: \(bone.name)") {
                            Picker("Выбрать кость", selection: Binding(
                                get: { viewModel.selectedBoneID ?? bone.id },
                                set: { newID in
                                    viewModel.selectedBoneID = newID
                                    loadCurrentValues()
                                }
                            )) {
                                ForEach(item.bones) { b in
                                    Text(b.name).tag(b.id)
                                }
                            }

                            VStack(alignment: .leading) {
                                Text("Поворот: \(Int(angleDeg))°").font(.caption)
                                Slider(value: $angleDeg, in: -180...180)
                                    .onChange(of: angleDeg) { val in
                                        viewModel.setSelectedRotation(angle: val * .pi / 180.0)
                                    }
                            }
                            VStack(alignment: .leading) {
                                Text("Растяжение X: \(String(format: "%.2f", scaleX))").font(.caption)
                                Slider(value: $scaleX, in: 0.25...3.0)
                                    .onChange(of: scaleX) { _ in viewModel.setSelectedScale(x: scaleX, y: scaleY) }
                            }
                            VStack(alignment: .leading) {
                                Text("Растяжение Y: \(String(format: "%.2f", scaleY))").font(.caption)
                                Slider(value: $scaleY, in: 0.25...3.0)
                                    .onChange(of: scaleY) { _ in viewModel.setSelectedScale(x: scaleX, y: scaleY) }
                            }
                            Button("Сбросить позу кости") {
                                angleDeg = 0; scaleX = 1; scaleY = 1
                                viewModel.setSelectedRotation(angle: 0)
                                viewModel.setSelectedScale(x: 1, y: 1)
                            }
                        }
                    }

                    Section("Действия") {
                        Button("Сохранить в библиотеку") {
                            viewModel.saveSelectedItemToLibrary()
                        }
                        Button("Дублировать объект") {
                            viewModel.duplicateSelectedItem()
                            dismiss()
                        }
                        Button("Удалить объект", role: .destructive) {
                            viewModel.deleteSelected()
                            dismiss()
                        }
                    }
                } else {
                    Section {
                        Text("Выберите персонажа, предмет или кость на холсте.")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Свойства кости / объекта")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                }
            }
            .onAppear(perform: loadCurrentValues)
        }
    }

    private func loadCurrentValues() {
        if let bub = viewModel.selectedBubble {
            opacity = bub.opacity
            return
        }
        guard let itemID = viewModel.selectedItemID else { return }
        opacity = viewModel.currentFrame.itemOpacities[itemID] ?? 1.0
        if let boneID = viewModel.selectedBoneID,
           let pose = viewModel.currentFrame.itemPoses[itemID]?[boneID] {
            angleDeg = pose.angle * 180.0 / .pi
            scaleX = pose.scaleX
            scaleY = pose.scaleY
        } else {
            angleDeg = 0; scaleX = 1; scaleY = 1
        }
    }
}

public struct AttachBoneSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var chosenItemID: UUID?
    @State private var chosenBoneID: UUID?

    private var candidateItems: [SceneItem] {
        viewModel.project.items.filter { $0.id != viewModel.selectedItemID }
    }

    public var body: some View {
        NavigationStack {
            Form {
                if let current = viewModel.selectedItem {
                    Section("Привязать «\(current.name)»") {
                        if current.attachment != nil {
                            Button("Отвязать от кости", role: .destructive) {
                                viewModel.attachSelectedItem(to: nil, targetBoneID: nil)
                                dismiss()
                            }
                        }

                        if candidateItems.isEmpty {
                            Text("Добавьте ещё хотя бы один объект на сцену.")
                                .foregroundColor(.secondary)
                        } else {
                            Picker("Целевой объект", selection: $chosenItemID) {
                                ForEach(candidateItems) { item in
                                    Text(item.name).tag(Optional(item.id))
                                }
                            }
                            if let tid = chosenItemID,
                               let target = candidateItems.first(where: { $0.id == tid }) {
                                Picker("Кость", selection: $chosenBoneID) {
                                    ForEach(target.bones) { b in
                                        Text(b.name).tag(Optional(b.id))
                                    }
                                }
                            }
                            Button("Привязать") {
                                viewModel.attachSelectedItem(to: chosenItemID, targetBoneID: chosenBoneID)
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(chosenItemID == nil || chosenBoneID == nil)
                        }
                    }
                }
            }
            .navigationTitle("Привязка к кости")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .onAppear {
                chosenItemID = candidateItems.first?.id
                chosenBoneID = candidateItems.first?.bones.first?.id
            }
            .onChange(of: chosenItemID) { newID in
                chosenBoneID = candidateItems.first(where: { $0.id == newID })?.bones.first?.id
            }
        }
    }
}
