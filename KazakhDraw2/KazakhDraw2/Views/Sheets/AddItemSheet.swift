import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

public struct AddItemSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedCategory: SceneItemCategory = .character
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showJSONImporter = false
    @State private var shareItem: URL?

    private var filteredItems: [LibraryItem] {
        if selectedCategory == .custom {
            return viewModel.customLibrary
        }
        return viewModel.allLibraryItems.filter { $0.category == selectedCategory }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                // Quick creation row
                HStack(spacing: 8) {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            viewModel.activeSheet = .textBubble(nil)
                        }
                    } label: {
                        Label("Текст / Баббл", systemImage: "text.bubble.fill")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("Импорт PNG", systemImage: "photo.badge.plus")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            viewModel.activeSheet = .constructor
                        }
                    } label: {
                        Label("Конструктор", systemImage: "hammer.fill")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        showJSONImporter = true
                    } label: {
                        Label("JSON", systemImage: "square.and.arrow.down")
                            .font(.caption.bold())
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.horizontal)
                .padding(.top, 8)

                // Category selector
                Picker("Категория", selection: $selectedCategory) {
                    ForEach(SceneItemCategory.allCases) { cat in
                        Text(cat.displayName).tag(cat)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                // Grid of items
                if filteredItems.isEmpty {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: "tray")
                            .font(.system(size: 36))
                            .foregroundColor(.secondary)
                        Text("Здесь пока пусто")
                            .foregroundColor(.secondary)
                        Text("Создайте фигуру в Конструкторе или импортируйте PNG / JSON")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                            ForEach(filteredItems) { item in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Image(systemName: iconFor(item.category))
                                            .font(.title2)
                                            .foregroundColor(viewModel.appearance.activeAccent.color)
                                        Spacer()
                                        if !item.isBuiltIn {
                                            Menu {
                                                Button("Экспорт JSON") {
                                                    if let data = DatabaseManager.shared.exportLibraryItemJSON(item) {
                                                        let url = MediaStorage.shared.tempExportURL(fileName: "\(item.name).json")
                                                        try? data.write(to: url)
                                                        shareItem = url
                                                    }
                                                }
                                                Button("Удалить", role: .destructive) {
                                                    viewModel.deleteCustomLibraryItem(item)
                                                }
                                            } label: {
                                                Image(systemName: "ellipsis.circle")
                                                    .foregroundColor(.secondary)
                                            }
                                        }
                                    }
                                    Text(item.name)
                                        .font(.subheadline.bold())
                                        .lineLimit(1)
                                    Text(item.description.isEmpty ? "\(item.bones.count) кост." : item.description)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(2)

                                    Button("Добавить на сцену") {
                                        viewModel.addItem(from: item)
                                        dismiss()
                                    }
                                    .font(.caption.bold())
                                    .buttonStyle(.borderedProminent)
                                    .frame(maxWidth: .infinity)
                                }
                                .padding(10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color(.secondarySystemBackground))
                                )
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Добавить на сцену")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .onChange(of: selectedPhotoItem) { newItem in
                guard let newItem = newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        await MainActor.run {
                            viewModel.addSpritePNG(image: img, name: "Спрайт")
                            dismiss()
                        }
                    }
                }
            }
            .fileImporter(isPresented: $showJSONImporter, allowedContentTypes: [.json]) { result in
                if case .success(let url) = result {
                    let ok = url.startAccessingSecurityScopedResource()
                    defer { if ok { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url),
                       let imported = DatabaseManager.shared.importLibraryItemJSON(data) {
                        viewModel.customLibrary.insert(imported, at: 0)
                        viewModel.showToast("Импортирован: \(imported.name)")
                    } else {
                        viewModel.showToast("Ошибка чтения JSON-файла")
                    }
                }
            }
            .sheet(item: Binding(
                get: { shareItem.map { IdentifiableURL(url: $0) } },
                set: { shareItem = $0?.url }
            )) { wrapper in
                ShareSheet(items: [wrapper.url])
            }
        }
    }

    private func iconFor(_ cat: SceneItemCategory) -> String {
        switch cat {
        case .character: return "figure.walk"
        case .prop: return "shield.fill"
        case .sprite: return "photo.fill"
        case .custom: return "star.fill"
        }
    }
}

public struct IdentifiableURL: Identifiable {
    public let id = UUID()
    public let url: URL
}
