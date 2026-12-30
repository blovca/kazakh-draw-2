import SwiftUI
import UIKit

/// Reusable styled panel modifier that respects AppearanceSettings (blur, opacity, corner radius, border).
public struct StyledPanelModifier: ViewModifier {
    let appearance: AppearanceSettings
    let cornerRadius: CGFloat

    public func body(content: Content) -> some View {
        let bgColor = appearance.palette.panelBg.color.opacity(appearance.panelOpacity)
        return content
            .background {
                ZStack {
                    if appearance.enableBlur {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                    }
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(bgColor)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(appearance.palette.panelBorder.color.opacity(0.65), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(color: Color.black.opacity(appearance.palette.isLight ? 0.12 : 0.35), radius: 8, y: 3)
    }
}

public extension View {
    func styledPanel(_ appearance: AppearanceSettings, radius: CGFloat? = nil) -> some View {
        let r = radius ?? appearance.buttonCornerRadius(for: 36)
        return modifier(StyledPanelModifier(appearance: appearance, cornerRadius: r))
    }
}

/// Classic compact toolbar button with optional label and active highlight.
public struct ToolButton: View {
    let icon: String
    let label: String?
    let isActive: Bool
    let isDestructive: Bool
    let appearance: AppearanceSettings
    let size: CGFloat
    let action: () -> Void

    public init(
        icon: String,
        label: String? = nil,
        isActive: Bool = false,
        isDestructive: Bool = false,
        appearance: AppearanceSettings,
        size: CGFloat? = nil,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.label = label
        self.isActive = isActive
        self.isDestructive = isDestructive
        self.appearance = appearance
        self.size = size ?? CGFloat(appearance.toolbarButtonSize)
        self.action = action
    }

    public var body: some View {
        let radius = appearance.buttonCornerRadius(for: size)
        let fg: Color = {
            if isDestructive { return appearance.palette.danger.color }
            if isActive { return .white }
            return appearance.palette.textPrimary.color
        }()
        let bg: Color = {
            if isActive { return appearance.activeAccent.color }
            return appearance.palette.textPrimary.color.opacity(appearance.palette.isLight ? 0.06 : 0.09)
        }()

        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: appearance.symbolName(icon))
                    .font(.system(size: max(15, size * 0.40), weight: .semibold))
                if appearance.showLabels, let label = label, !label.isEmpty {
                    Text(label)
                        .font(.system(size: max(8, size * 0.19), weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .foregroundColor(fg)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        isActive ? appearance.activeAccent.color.opacity(0.9) : appearance.palette.panelBorder.color.opacity(0.35),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

/// Small UIKit Share Sheet wrapper for exporting MP4, GIF, PNG sequence, or JSON rigs.
public struct ShareSheet: UIViewControllerRepresentable {
    public let items: [Any]
    public init(items: [Any]) { self.items = items }
    public func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
