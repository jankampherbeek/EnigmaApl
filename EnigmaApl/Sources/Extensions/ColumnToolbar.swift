// ColumnToolbar.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

// Buttons of a screen (help, factsheet, export, ...) in a bar at the top of its column.
// The window toolbar hides buttons that do not fit behind an overflow menu; this bar keeps all buttons visible
// and continues on a next line when the column is too narrow. The bar stays in place when the content scrolls.

extension View {
    /// Shows `content` (buttons, menus, pickers) in a bar at the top of this view.
    /// The bar is hidden when `content` is empty.
    func columnToolbar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            ColumnToolbarBar(content: content())
        }
    }
}

private struct ColumnToolbarBar<Content: View>: View {
    let content: Content

    var body: some View {
        Group(subviews: content) { items in
            if !items.isEmpty {
                FlowLayout(spacing: 8, lineSpacing: 6) {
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
            let size = subviews[index].sizeThatFits(.unspecified)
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
