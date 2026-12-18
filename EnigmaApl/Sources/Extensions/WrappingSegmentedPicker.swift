// WrappingSegmentedPicker.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

/// Tab buttons above a result screen. Shows a segmented picker when all options fit on one line; when the
/// column is too narrow, the options become separate buttons that continue on a next line (like the
/// button rows in EnigmaWin), so no option is ever cut off.
///
/// Use it like a `Picker` with tagged options:
/// ```swift
/// WrappingSegmentedPicker(selection: $selectedTab) {
///     Text(t(Keys.tabPositions)).tag(Tab.positions)
///     Text(t(Keys.tabWheel)).tag(Tab.wheel)
/// }
/// ```
struct WrappingSegmentedPicker<SelectionValue: Hashable, Content: View>: View {
    @Binding var selection: SelectionValue
    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Picker("", selection: $selection) { content }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()

            Group(subviews: content) { options in
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(options) { option in
                        if let value = option.containerValues.tag(for: SelectionValue.self) {
                            OptionButton(isSelected: value == selection) { selection = value } label: { option }
                        }
                    }
                }
            }
        }
    }
}

/// One option in the wrapped form: the selected option is shown as a prominent button.
private struct OptionButton<Label: View>: View {
    let isSelected: Bool
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        if isSelected {
            Button(action: action) { label }
                .buttonStyle(.borderedProminent)
        } else {
            Button(action: action) { label }
                .buttonStyle(.bordered)
        }
    }
}
