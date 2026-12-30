import SwiftUI

/// Classic Drawing Cartoons 2 circular radial context menu orbiting the selected object/bone.
public struct RadialContextMenu: View {
    @ObservedObject var viewModel: EditorViewModel
    let anchor: CGPoint

    @State private var appear = false

    private struct RadialAction: Identifiable {
        let id: String
        let icon: String
        let label: String
        let isDestructive: Bool
        let handler: () -> Void
    }

    private var actions: [RadialAction] {
        if viewModel.selectedBubbleID != nil {
            return [
                RadialAction(id: "edit", icon: "pencil", label: "Текст", isDestructive: false) {
                    viewModel.showRadialMenu = false
                    viewModel.activeSheet = .textBubble(viewModel.selectedBubbleID)
                },
                RadialAction(id: "scale", icon: "arrow.up.left.and.arrow.down.right", label: "Масштаб", isDestructive: false) {
                    viewModel.toolMode = .scale
                    viewModel.showRadialMenu = false
                },
                RadialAction(id: "opacity", icon: "circle.lefthalf.filled", label: "Прозр.", isDestructive: false) {
                    viewModel.showRadialMenu = false
                    viewModel.activeSheet = .editBone
                },
                RadialAction(id: "delete", icon: "trash", label: "Удалить", isDestructive: true) {
                    viewModel.deleteSelected()
                }
            ]
        }

        return [
            RadialAction(id: "move", icon: "arrow.up.and.down.and.arrow.left.and.right", label: "Двигать", isDestructive: false) {
                viewModel.toolMode = .move
                viewModel.showRadialMenu = false
            },
            RadialAction(id: "rotate", icon: "arrow.clockwise", label: "Поворот", isDestructive: false) {
                viewModel.toolMode = .pose
                viewModel.showRadialMenu = false
            },
            RadialAction(id: "scale", icon: "arrow.up.left.and.arrow.down.right", label: "Масштаб", isDestructive: false) {
                viewModel.toolMode = .scale
                viewModel.showRadialMenu = false
            },
            RadialAction(id: "flip", icon: "arrow.left.and.right.righttriangle.left.righttriangle.right", label: "Отразить", isDestructive: false) {
                viewModel.flipSelectedItemHorizontal()
                viewModel.showRadialMenu = false
            },
            RadialAction(id: "layerUp", icon: "square.stack.3d.up", label: "Слой ↑", isDestructive: false) {
                viewModel.moveSelectedItemLayer(up: true)
            },
            RadialAction(id: "layerDown", icon: "square.stack.3d.down.right", label: "Слой ↓", isDestructive: false) {
                viewModel.moveSelectedItemLayer(up: false)
            },
            RadialAction(id: "opacity", icon: "slider.horizontal.3", label: "Свойства", isDestructive: false) {
                viewModel.showRadialMenu = false
                viewModel.activeSheet = .editBone
            },
            RadialAction(id: "attach", icon: "link", label: "Привязать", isDestructive: false) {
                viewModel.showRadialMenu = false
                viewModel.activeSheet = .attachBone
            },
            RadialAction(id: "delete", icon: "trash", label: "Удалить", isDestructive: true) {
                viewModel.deleteSelected()
            }
        ]
    }

    public var body: some View {
        let items = actions
        let radius: CGFloat = items.count <= 4 ? 76 : 96
        let btnSize: CGFloat = 52
        let appearance = viewModel.appearance

        ZStack {
            // Dismiss backdrop
            Color.black.opacity(0.08)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.8)) {
                        viewModel.showRadialMenu = false
                    }
                }

            // Center close/selected indicator
            Button {
                viewModel.showRadialMenu = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(appearance.activeAccent.color))
                    .shadow(radius: 6)
            }
            .position(anchor)

            // Orbiting circular buttons
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, act in
                let angle = (Double(idx) / Double(items.count)) * 2.0 * .pi - .pi / 2.0
                let dist = appear ? radius : 8
                let x = anchor.x + CGFloat(cos(angle)) * dist
                let y = anchor.y + CGFloat(sin(angle)) * dist

                Button(action: act.handler) {
                    VStack(spacing: 2) {
                        Image(systemName: appearance.symbolName(act.icon))
                            .font(.system(size: 17, weight: .semibold))
                        Text(act.label)
                            .font(.system(size: 8.5, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundColor(act.isDestructive ? appearance.palette.danger.color : appearance.palette.textPrimary.color)
                    .frame(width: btnSize, height: btnSize)
                    .background(
                        Circle()
                            .fill(appearance.palette.panelBg.color.opacity(max(0.85, appearance.panelOpacity)))
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(
                                act.isDestructive ? appearance.palette.danger.color.opacity(0.8) : appearance.activeAccent.color.opacity(0.65),
                                lineWidth: 1.5
                            )
                    )
                    .shadow(color: .black.opacity(0.28), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .scaleEffect(appear ? 1.0 : 0.25)
                .opacity(appear ? 1.0 : 0.0)
                .position(x: x, y: y)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                appear = true
            }
        }
    }
}
