// AdaptiveScrollView.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

// A vertical scroll view that also scrolls horizontally when its content does not fit in the width.
// The content gets the width of the scroll view, as in a normal vertical scroll view, so text wraps and flexible
// content fills the width. Only when the content needs more width than is available (fixed table columns, fixed
// frames), the content gets that minimum width and a horizontal scroller is shown.

struct AdaptiveScrollView<Content: View>: View {
    private let content: Content

    @State private var minimumWidth: CGFloat = 0
    @State private var viewportWidth: CGFloat = 0

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    private var scrollsHorizontally: Bool {
        viewportWidth > 0 && minimumWidth > viewportWidth + 0.5
    }

    var body: some View {
        ScrollView(scrollsHorizontally ? [.vertical, .horizontal] : .vertical) {
            MinimumWidthLayout(report: { width in
                if abs(width - minimumWidth) >= 1 { minimumWidth = width }
            }) {
                // Same implicit stack as a vertical ScrollView uses for several views.
                VStack { content }
            }
            .frame(width: scrollsHorizontally ? minimumWidth : nil)
        }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.containerSize.width
        } action: { _, width in
            if abs(width - viewportWidth) >= 1 { viewportWidth = width }
        }
    }
}

/// Lays out its content as usual, and reports the smallest width the content can have without being cut off.
private struct MinimumWidthLayout: Layout {
    let report: (CGFloat) -> Void

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let minimum = view.sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
        // State cannot change during a layout pass; report afterwards.
        if minimum.isFinite { DispatchQueue.main.async { report(minimum.rounded(.up)) } }
        return view.sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
