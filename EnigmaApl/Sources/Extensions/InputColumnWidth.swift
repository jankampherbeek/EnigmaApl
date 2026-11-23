// InputColumnWidth.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

// Makes a column of the NavigationSplitView at least as wide as its widest input row.
// Input rows for date, time and location have a fixed width (`inputRowWidth()`) and report the width they need.
// The column (`fitsInputRows()`) uses the largest reported width as its minimum, so the divider moves
// automatically when a screen with wider input is opened. People can still drag the divider, down to that minimum.
// The middle column (`fitsInputRows(measuresContent: true)`) also measures the ideal width of its whole screen,
// so all information of an input screen is visible when it is opened.

private let inputColumnSpace = "inputColumn"

/// Space kept to the right of the widest input row, e.g. for padding and a scroller.
private let trailingMargin: CGFloat = 16

/// Space added to the ideal width of a column's content for a vertical scroller.
private let scrollerMargin: CGFloat = 16

private struct RequiredInputWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    /// Gives an input row its natural width and reports that width to the enclosing column.
    func inputRowWidth() -> some View {
        fixedSize(horizontal: true, vertical: false)
            .background(
                GeometryReader { geo in
                    let frame = geo.frame(in: .named(inputColumnSpace))
                    // maxX covers the leading insets when the row fits; width covers a row that overflows
                    // and is centered by its container.
                    Color.clear.preference(key: RequiredInputWidthKey.self,
                                           value: max(frame.maxX + trailingMargin, frame.width + 2 * trailingMargin))
                }
            )
    }

    /// Sets the minimum width of a split view column to the widest input row it contains.
    /// With `measuresContent`, the column is also made wide enough for the natural (ideal) width of its content,
    /// up to `maxContentWidth`, so an input screen shows all its information when it is opened.
    func fitsInputRows(measuresContent: Bool = false, maxContentWidth: CGFloat = 520) -> some View {
        modifier(FitsInputRows(measuresContent: measuresContent, maxContentWidth: maxContentWidth))
    }
}

private struct FitsInputRows: ViewModifier {
    let measuresContent: Bool
    let maxContentWidth: CGFloat
    @State private var rowsWidth: CGFloat = 0
    @State private var contentWidth: CGFloat = 0

    private var requiredWidth: CGFloat { max(rowsWidth, contentWidth) }

    func body(content: Content) -> some View {
        Group {
            if measuresContent {
                IdealWidthLayout(report: { ideal in
                    let width = min(ideal + scrollerMargin, maxContentWidth).rounded(.up)
                    if abs(width - contentWidth) >= 1 { contentWidth = width }
                }) {
                    content
                }
            } else {
                content
            }
        }
        .coordinateSpace(name: inputColumnSpace)
        .onPreferenceChange(RequiredInputWidthKey.self) { width in
            let rounded = width.rounded(.up)
            if rounded != rowsWidth { rowsWidth = rounded }
        }
        .frame(minWidth: requiredWidth > 0 ? requiredWidth : nil)
    }
}

/// Lays out its content as usual, and reports the width the content would like to have when it is not limited.
private struct IdealWidthLayout: Layout {
    let report: (CGFloat) -> Void

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let ideal = view.sizeThatFits(ProposedViewSize(width: nil, height: proposal.height)).width
        // State cannot change during a layout pass; report afterwards.
        if ideal.isFinite { DispatchQueue.main.async { report(ideal) } }
        return view.sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
