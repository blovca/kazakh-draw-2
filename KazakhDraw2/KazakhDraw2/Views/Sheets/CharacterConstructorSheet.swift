import SwiftUI
import PhotosUI

/// Built-in Character & Prop Constructor allowing users to build rigged objects
/// from vector primitives (lines, circles, rects, polygons) or PNG sprites and save to their library.
public struct CharacterConstructorSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var itemName: String = "Мой персонаж"
    @State private var bones: [BoneDefinition] = []
    @State private var selectedBoneIdx: Int = 0

    // New shape builder controls
    @State private var shapeKind: PrimitiveKind = .circle
    @State private var fillColor: Color = Color(red: 0, green: 0.69, blue: 0.79)
    @State private var strokeColor: Color = .black
    @State private var strokeWidth: Double = 6
    @State private var hasFill: Bool = true
    @State private var hasStroke: Bool = true
    @State private var sizeW: Double = 46
    @State private var sizeH: Double = 46
    @State private var offsetX: Double = 0
    @State private var offsetY: Double = 24
    @State private var newBoneName: String = "Новая кость"
    @State private var newBoneLength: Double = 55
    @State private var photoPickerItem: PhotosPickerItem?

    public var body: some View {
        NavigationStack {
            HStack(spacing: 12) {
                // Live preview canvas on the left
                VStack {
                    Text("Предпросмотр")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                    GeometryReader { geo in
                        Canvas { ctx, size in
                            let bg = CGRect(origin: .zero, size: size)
                            ctx.fill(Path(bg), with: .color(.white))
                            let previewItem = SceneItem(name: itemName, bones: bones)
                            let frame = AnimationFrame()
                            let opts: FrameRenderer.RenderOptions = {
                                var o = FrameRenderer.RenderOptions()
                                o.showGrid = true
                                o.showPivots = true
                                o.selectedItemID = previewItem.id
                                o.selectedBoneID = bones.indices.contains(selectedBoneIdx) ? bones[selectedBoneIdx].id : nil
                                o.overrideCamera = CameraState(position: Vec2(0, 40), zoom: 1.35)
                                return o
                            }()
                            let img = FrameRenderer.renderToImage(
                                project: CartoonProject(items: [previewItem], frames: [frame]),
                                frame: frame,
                                size: CGSize(width: max(120, size.width), height: max(120, size.height)),
                                options: opts
                            )
                            ctx.draw(Image(uiImage: img), in: bg)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.gray.opacity(0.35), lineWidth: 1))

                    HStack {
                        Button("Сохранить в библиотеку") {
                            saveItem(addToScene: false)
                        }
                        .buttonStyle(.bordered)
                        Button("Сохранить и добавить") {
                            saveItem(addToScene: true)
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(.leading)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)

                // Inspector controls on the right
                Form {
                    Section("Основное") {
                        TextField("Название предмета", text: $itemName)
                    }

                    Section("Иерархия костей (\(bones.count))") {
                        ForEach(Array(bones.enumerated()), id: \.element.id) { idx, b in
                            HStack {
                                Button {
                                    selectedBoneIdx = idx
                                } label: {
                                    HStack {
                                        Image(systemName: b.isRoot ? "circle.fill" : "link")
                                            .foregroundColor(idx == selectedBoneIdx ? .orange : .accentColor)
                                        Text(b.name).foregroundColor(.primary)
                                        Spacer()
                                        Text("\(b.shapes.count) фиг.")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }

                        HStack {
                            TextField("Имя кости", text: $newBoneName)
                            Button("Добавить кость") {
                                addBone()
                            }
                            .buttonStyle(.bordered)
                        }
                        Slider(value: $newBoneLength, in: 20...140) {
                            Text("Длина")
                        }
                        Text("Длина новой кости: \(Int(newBoneLength)) px").font(.caption)
                    }

                    Section("Добавить примитив к выбранной кости") {
                        Picker("Фигура", selection: $shapeKind) {
                            ForEach([PrimitiveKind.line, .circle, .rect, .polygon]) { k in
                                Text(k.displayName).tag(k)
                            }
                        }
                        .pickerStyle(.segmented)

                        HStack {
                            Toggle("Заливка", isOn: $hasFill)
                            Toggle("Обводка", isOn: $hasStroke)
                        }
                        if hasFill {
                            ColorPicker("Цвет заливки", selection: $fillColor)
                        }
                        if hasStroke {
                            ColorPicker("Цвет обводки", selection: $strokeColor)
                            Slider(value: $strokeWidth, in: 1...28)
                            Text("Толщина обводки: \(Int(strokeWidth)) px").font(.caption)
                        }

                        VStack(alignment: .leading) {
                            Text("Ширина: \(Int(sizeW)) • Высота: \(Int(sizeH))").font(.caption)
                            HStack {
                                Slider(value: $sizeW, in: 8...180)
                                Slider(value: $sizeH, in: 8...180)
                            }
                            Text("Смещение X: \(Int(offsetX)) • Y: \(Int(offsetY))").font(.caption)
                            HStack {
                                Slider(value: $offsetX, in: -100...100)
                                Slider(value: $offsetY, in: -100...140)
                            }
                        }

                        HStack {
                            Button("Добавить фигуру") {
                                addShapeToSelectedBone()
                            }
                            .buttonStyle(.borderedProminent)

                            PhotosPicker(selection: $photoPickerItem, matching: .images) {
                                Label("PNG", systemImage: "photo")
                            }
                            .buttonStyle(.bordered)
                        }

                        if bones.indices.contains(selectedBoneIdx), !bones[selectedBoneIdx].shapes.isEmpty {
                            Button("Убрать последнюю фигуру", role: .destructive) {
                                bones[selectedBoneIdx].shapes.removeLast()
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Конструктор фигур")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .onAppear {
                if bones.isEmpty {
                    let root = BoneDefinition(
                        name: "Корень (Root)",
                        parentID: nil,
                        length: 60,
                        shapes: [
                            PrimitiveShape(
                                kind: .circle,
                                start: Vec2(0, 26),
                                size: Vec2(48, 48),
                                fillColor: .kazakhSky,
                                strokeColor: .black,
                                strokeWidth: 3.5,
                                hasFill: true,
                                hasStroke: true
                            )
                        ]
                    )
                    bones = [root]
                    selectedBoneIdx = 0
                }
            }
            .onChange(of: photoPickerItem) { item in
                guard let item = item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let img = UIImage(data: data),
                       let fileName = MediaStorage.shared.savePNG(image: img, preferredName: "part") {
                        await MainActor.run {
                            guard bones.indices.contains(selectedBoneIdx) else { return }
                            let sprite = PrimitiveShape(
                                kind: .spritePNG,
                                start: Vec2(offsetX, offsetY),
                                size: Vec2(sizeW * 1.5, sizeH * 1.5),
                                hasFill: false,
                                hasStroke: false,
                                imageFileName: fileName
                            )
                            bones[selectedBoneIdx].shapes.append(sprite)
                        }
                    }
                }
            }
        }
    }

    private func addBone() {
        let parent = bones.indices.contains(selectedBoneIdx) ? bones[selectedBoneIdx] : nil
        let newBone = BoneDefinition(
            name: newBoneName.isEmpty ? "Кость \(bones.count + 1)" : newBoneName,
            parentID: parent?.id,
            length: newBoneLength,
            restOffset: Vec2(0, parent?.length ?? 0),
            supportsIK: parent != nil && !(parent?.isRoot ?? true),
            shapes: [
                PrimitiveShape(
                    kind: .line,
                    start: .zero,
                    end: Vec2(0, newBoneLength),
                    strokeColor: CodableColor(strokeColor),
                    strokeWidth: max(6, strokeWidth),
                    hasFill: false,
                    hasStroke: true
                )
            ]
        )
        bones.append(newBone)
        selectedBoneIdx = bones.count - 1
        newBoneName = "Кость \(bones.count + 1)"
    }

    private func addShapeToSelectedBone() {
        guard bones.indices.contains(selectedBoneIdx) else { return }
        let fc = CodableColor(fillColor)
        let sc = CodableColor(strokeColor)
        let shape: PrimitiveShape
        switch shapeKind {
        case .line, .capsule:
            shape = PrimitiveShape(
                kind: .line,
                start: Vec2(offsetX, offsetY),
                end: Vec2(offsetX, offsetY + sizeH),
                fillColor: fc, strokeColor: sc, strokeWidth: strokeWidth,
                hasFill: false, hasStroke: true
            )
        case .circle:
            shape = PrimitiveShape(
                kind: .circle,
                start: Vec2(offsetX, offsetY),
                size: Vec2(sizeW, sizeH),
                fillColor: fc, strokeColor: sc, strokeWidth: strokeWidth,
                hasFill: hasFill, hasStroke: hasStroke
            )
        case .rect:
            shape = PrimitiveShape(
                kind: .rect,
                start: Vec2(offsetX, offsetY),
                size: Vec2(sizeW, sizeH),
                fillColor: fc, strokeColor: sc, strokeWidth: strokeWidth,
                hasFill: hasFill, hasStroke: hasStroke, cornerRadius: 8
            )
        case .polygon:
            let hw = sizeW / 2, hh = sizeH / 2
            let pts = [
                Vec2(offsetX, offsetY - hh),
                Vec2(offsetX + hw, offsetY + hh),
                Vec2(offsetX - hw, offsetY + hh)
            ]
            shape = PrimitiveShape(
                kind: .polygon,
                points: pts,
                fillColor: fc, strokeColor: sc, strokeWidth: strokeWidth,
                hasFill: hasFill, hasStroke: hasStroke
            )
        case .spritePNG:
            return
        }
        bones[selectedBoneIdx].shapes.append(shape)
    }

    private func saveItem(addToScene: Bool) {
        let item = LibraryItem(
            name: itemName.isEmpty ? "Мой предмет" : itemName,
            category: .custom,
            description: "Создано в конструкторе (\(bones.count) кост.)",
            isBuiltIn: false,
            bones: bones
        )
        viewModel.saveCustomLibraryItem(item, alsoAddToScene: addToScene)
    }
}
