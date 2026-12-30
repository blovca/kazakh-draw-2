import Foundation

/// A reusable rigged character/prop template stored in the local library and exportable as JSON.
public struct LibraryItem: Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var category: SceneItemCategory
    public var description: String
    public var isBuiltIn: Bool
    public var bones: [BoneDefinition]
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        category: SceneItemCategory,
        description: String = "",
        isBuiltIn: Bool = false,
        bones: [BoneDefinition],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.description = description
        self.isBuiltIn = isBuiltIn
        self.bones = bones
        self.createdAt = createdAt
    }

    /// Instantiates a fresh SceneItem with remapped bone UUIDs so multiple copies stay independent.
    public func instantiate(zIndex: Int = 0) -> SceneItem {
        var idMap: [UUID: UUID] = [:]
        for bone in bones {
            idMap[bone.id] = UUID()
        }
        let clonedBones = bones.map { b -> BoneDefinition in
            var copy = b
            copy.id = idMap[b.id] ?? UUID()
            copy.parentID = b.parentID.flatMap { idMap[$0] }
            copy.shapes = b.shapes.map { s in
                var sc = s
                sc.id = UUID()
                return sc
            }
            return copy
        }
        return SceneItem(
            name: name,
            category: category,
            bones: clonedBones,
            zIndex: zIndex,
            ikEnabled: category == .character
        )
    }

    public static func from(sceneItem: SceneItem, description: String = "Пользовательский предмет") -> LibraryItem {
        LibraryItem(
            name: sceneItem.name,
            category: .custom,
            description: description,
            isBuiltIn: false,
            bones: sceneItem.bones
        )
    }
}
