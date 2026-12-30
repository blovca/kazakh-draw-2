import SwiftUI

/// Dedicated «Оформление» section applying every design customization live without restart.
public struct AppearanceSettingsSheet: View {
    @ObservedObject var viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        NavigationStack {
            Form {
                // Themes & Colors
                Section("Темы и цвета") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                        ForEach(AppTheme.allCases) { theme in
                            let selected = viewModel.appearance.theme == theme
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    viewModel.appearance.theme = theme
                                }
                            } label: {
                                VStack(spacing: 6) {
                                    HStack(spacing: 4) {
                                        Circle().fill(theme.palette.windowBg.color).frame(width: 16, height: 16)
                                        Circle().fill(theme.palette.panelBg.color).frame(width: 16, height: 16)
                                        Circle().fill(theme.palette.defaultAccent.color).frame(width: 16, height: 16)
                                    }
                                    Text(theme.displayName)
                                        .font(.caption.bold())
                                        .foregroundColor(theme.palette.textPrimary.color)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(theme.palette.windowBg.color)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .strokeBorder(selected ? viewModel.appearance.activeAccent.color : theme.palette.panelBorder.color, lineWidth: selected ? 3 : 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)

                    Toggle("Свой акцентный цвет", isOn: $viewModel.appearance.useCustomAccent)
                    if viewModel.appearance.useCustomAccent {
                        ColorPicker(
                            "Акцентный цвет",
                            selection: Binding(
                                get: { viewModel.appearance.customAccentColor.color },
                                set: { viewModel.appearance.customAccentColor = CodableColor($0) }
                            )
                        )
                    }
                }

                // Panel Look
                Section("Внешний вид панелей") {
                    Picker("Скругление кнопок", selection: $viewModel.appearance.cornerStyle) {
                        ForEach(ButtonCornerStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Стиль иконок", selection: $viewModel.appearance.iconStyle) {
                        ForEach(IconStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Размытие (Blur / Glassmorphism)", isOn: $viewModel.appearance.enableBlur)

                    VStack(alignment: .leading) {
                        Text("Прозрачность панелей: \(Int(viewModel.appearance.panelOpacity * 100))%").font(.caption)
                        Slider(value: $viewModel.appearance.panelOpacity, in: 0.35...1.0)
                    }
                }

                // Workspace Layout
                Section("Рабочее пространство") {
                    Picker("Панель инструментов", selection: $viewModel.appearance.toolbarPlacement) {
                        ForEach(ToolbarPlacement.allCases) { placement in
                            Text(placement.displayName).tag(placement)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading) {
                        Text("Размер кнопок: \(Int(viewModel.appearance.toolbarButtonSize)) pt").font(.caption)
                        Slider(value: $viewModel.appearance.toolbarButtonSize, in: 38...62)
                    }
                    VStack(alignment: .leading) {
                        Text("Высота ленты кадров: \(Int(viewModel.appearance.timelineHeight)) pt").font(.caption)
                        Slider(value: $viewModel.appearance.timelineHeight, in: 70...124)
                    }

                    Toggle("Показывать направляющие", isOn: $viewModel.appearance.showGuides)
                    Toggle("Показывать счётчик FPS", isOn: $viewModel.appearance.showFPSCounter)
                    Toggle("Показывать подписи кнопок", isOn: $viewModel.appearance.showLabels)
                }

                // Canvas & Bones
                Section("Кастомизация холста и костей") {
                    Picker("Стиль сетки", selection: $viewModel.appearance.gridStyle) {
                        ForEach(GridStyle.allCases) { g in
                            Text(g.displayName).tag(g)
                        }
                    }
                    .pickerStyle(.segmented)

                    if viewModel.appearance.gridStyle != .off {
                        ColorPicker(
                            "Цвет сетки",
                            selection: Binding(
                                get: { viewModel.appearance.gridColor.color },
                                set: { viewModel.appearance.gridColor = CodableColor($0) }
                            ),
                            supportsOpacity: true
                        )
                        VStack(alignment: .leading) {
                            Text("Шаг сетки: \(Int(viewModel.appearance.gridSpacing)) px").font(.caption)
                            Slider(value: $viewModel.appearance.gridSpacing, in: 20...120)
                        }
                    }

                    VStack(alignment: .leading) {
                        Text("Размер точек вращения (pivot): \(Int(viewModel.appearance.pivotRadius)) px").font(.caption)
                        Slider(value: $viewModel.appearance.pivotRadius, in: 6...18)
                    }

                    ColorPicker("Цвет корня (Root)", selection: Binding(
                        get: { viewModel.appearance.pivotRootColor.color },
                        set: { viewModel.appearance.pivotRootColor = CodableColor($0) }
                    ))
                    ColorPicker("Цвет суставов", selection: Binding(
                        get: { viewModel.appearance.pivotBoneColor.color },
                        set: { viewModel.appearance.pivotBoneColor = CodableColor($0) }
                    ))
                    ColorPicker("Цвет выбранного узла", selection: Binding(
                        get: { viewModel.appearance.pivotSelectedColor.color },
                        set: { viewModel.appearance.pivotSelectedColor = CodableColor($0) }
                    ))
                    ColorPicker("Цвет IK-узлов", selection: Binding(
                        get: { viewModel.appearance.pivotIKColor.color },
                        set: { viewModel.appearance.pivotIKColor = CodableColor($0) }
                    ))
                }

                // Onion Skin
                Section("Подсветка Onion Skin") {
                    VStack(alignment: .leading) {
                        Text("Прозрачность Onion Skin: \(Int(viewModel.appearance.onionOpacity * 100))%").font(.caption)
                        Slider(value: $viewModel.appearance.onionOpacity, in: 0.1...0.8)
                    }
                    ColorPicker("Предыдущий кадр", selection: Binding(
                        get: { viewModel.appearance.onionPrevColor.color },
                        set: { viewModel.appearance.onionPrevColor = CodableColor($0) }
                    ))
                    ColorPicker("Следующий кадр", selection: Binding(
                        get: { viewModel.appearance.onionNextColor.color },
                        set: { viewModel.appearance.onionNextColor = CodableColor($0) }
                    ))
                }

                Section {
                    Button("Сбросить к классическому стилю", role: .destructive) {
                        withAnimation {
                            viewModel.appearance = .classicDefault
                            viewModel.floatingToolbarOffset = .zero
                        }
                        viewModel.showToast("Классический стиль восстановлен")
                    }
                }
            }
            .navigationTitle("Оформление")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
