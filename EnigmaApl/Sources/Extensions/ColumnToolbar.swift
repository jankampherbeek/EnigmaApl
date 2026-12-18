// ColumnToolbar.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

// Buttons of a screen (help, factsheet, export, ...) in a bar at the top of its column.
// The window toolbar hides buttons that do not fit behind an overflow menu; this bar keeps all buttons visible
// and continues on a next line when the column is too narrow. The bar stays in place when the content scrolls.

/// A back button that a screen shows in its column bar instead of in the window toolbar,
/// so it appears in the column of the screen it leaves.
struct ColumnBackButton {
    let title: String
    let action: () -> Void
}

extension EnvironmentValues {
    /// Back button for the nearest `columnToolbar`; set with `columnBackButton(_:)`.
    @Entry var columnBackButton: ColumnBackButton? = nil
}

extension View {
    /// Shows `content` (buttons, menus, pickers) in a bar at the top of this view.
    /// A back button set with `columnBackButton(_:)` comes first.
    /// The bar is hidden when there is neither content nor a back button.
    func columnToolbar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        // The back button belongs to this bar only, not to bars further down in this view.
        environment(\.columnBackButton, nil)
            .safeAreaInset(edge: .top, spacing: 0) {
                ColumnToolbarBar(content: content())
            }
    }

    /// Shows a back button at the start of the column bar of this view.
    func columnBackButton(_ button: ColumnBackButton?) -> some View {
        environment(\.columnBackButton, button)
    }
}

private struct ColumnToolbarBar<Content: View>: View {
    let content: Content
    @Environment(\.columnBackButton) private var backButton

    var body: some View {
        Group(subviews: content) { items in
            if !items.isEmpty || backButton != nil {
                FlowLayout(spacing: 8, lineSpacing: 6) {
                    if let backButton {
                        Button(backButton.title, action: backButton.action)
                    }
                    ForEach(items) { item in item }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.bar)
                .overlay(alignment: .bottom) { Divider() }
            }
        }
    }
}

/// Places its subviews next to each other and continues on a next line when the width is used up.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = arrange(maxWidth: proposal.width ?? .infinity, subviews: subviews)
        let width = lines.map(\.width).max() ?? 0
        let height = lines.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(lines.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in arrange(maxWidth: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for item in line.items {
                subviews[item.index].place(at: CGPoint(x: x, y: y + (line.height - item.size.height) / 2),
                                           proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }

    private struct Item { let index: Int; let size: CGSize }
    private struct Line { var items: [Item] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(maxWidth: CGFloat, subviews: Subviews) -> [Line] {
        var lines: [Line] = []
        var line = Line()
        for index in subviews.indices {
            // Items keep their natural size; an item wider than the line gets a line of its own, and the
            // enclosing scroll view scrolls horizontally to show it.
            // An item that can adapt to a narrower width (such as a WrappingSegmentedPicker) is offered the
            // line width when its natural size does not fit.
            var size = subviews[index].sizeThatFits(.unspecified)
            if size.width > maxWidth, maxWidth.isFinite {
                size = subviews[index].sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            }
            let needed = line.items.isEmpty ? size.width : line.width + spacing + size.width
            if !line.items.isEmpty && needed > maxWidth {
                lines.append(line)
                line = Line()
            }
            line.width = line.items.isEmpty ? size.width : line.width + spacing + size.width
            line.height = max(line.height, size.height)
            line.items.append(Item(index: index, size: size))
        }
        if !line.items.isEmpty { lines.append(line) }
        return lines
    }
}
