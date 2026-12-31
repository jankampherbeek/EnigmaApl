// AdaptiveScrollView.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
#if os(macOS)
import AppKit
#endif

// A vertical scroll view that also scrolls horizontally when its content does not fit in the width.
// The content gets the width of the scroll view, as in a normal vertical scroll view, so text wraps and flexible
// content fills the width. Only when the content needs more width than is available (fixed table columns, fixed
// frames), the content gets that minimum width and a horizontal scroller is shown.
//
// A scroller that is always shown (the default when a mouse is connected) takes space from the content. If the layout
// depended on whether scrollers are shown, this could go on forever: with the scroller the content is narrower, gets
// another height (a chart wheel) or wraps differently (buttons), so the scroller disappears, the content gets wider,
// the scroller appears again, and so on. Therefore the layout depends only on the size of the scroll view itself:
// content that does not fit in the height at full width always leaves room for the vertical scroller.

struct AdaptiveScrollView<Content: View>: View {
    private let content: Content

    @Environment(\.isExporting) private var isExporting
    @State private var needs = ScrollNeeds()
    /// Size of the scroll view itself, whether or not scrollers are shown.
    @State private var outerSize: CGSize = .zero

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    private var scrollsHorizontally: Bool {
        outerSize.width > 0
            && needs.minimumWidth > outerSize.width - (needs.verticalScroller ? scrollerWidth : 0) + 0.5
    }

    /// The width a vertical scroller takes from the content; 0 when scrollers are drawn over the content.
    private var scrollerWidth: CGFloat {
        #if os(macOS)
        NSScroller.preferredScrollerStyle == .legacy
            ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
            : 0
        #else
        0
        #endif
    }

    @ViewBuilder
    var body: some View {
        // Scroll views are not drawn in an export.
        if isExporting {
            VStack { content }
        } else {
            scrollView
        }
    }

    private var scrollView: some View {
        ScrollView(scrollsHorizontally ? [.vertical, .horizontal] : .vertical) {
            AdaptiveScrollLayout(outerSize: outerSize, scrollerWidth: scrollerWidth, report: { newNeeds in
                if abs(newNeeds.minimumWidth - needs.minimumWidth) >= 1
                    || newNeeds.verticalScroller != needs.verticalScroller {
                    needs = newNeeds
                }
            }) {
                // Same implicit stack as a vertical ScrollView uses for several views.
                VStack { content }
            }
            .frame(width: scrollsHorizontally ? needs.minimumWidth : nil)
        }
        .onGeometryChange(for: CGSize.self) { geometry in
            geometry.size
        } action: { size in
            outerSize = size
        }
    }
}

/// What the content needs from the scroll view, independent of the scrollers that are currently shown.
private struct ScrollNeeds {
    /// The smallest width the content can have without being cut off.
    var minimumWidth: CGFloat = 0
    /// True if the content does not fit in the height when it gets the full width.
    var verticalScroller = false
}

/// Lays out its content as usual, but keeps room for a vertical scroller if the content needs one, and reports
/// what the content needs.
private struct AdaptiveScrollLayout: Layout {
    let outerSize: CGSize
    let scrollerWidth: CGFloat
    let report: (ScrollNeeds) -> Void

    private func needs(of view: LayoutSubview) -> ScrollNeeds {
        let minimum = view.sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
        var needs = ScrollNeeds(minimumWidth: minimum.isFinite ? minimum.rounded(.up) : 0)
        // Only relevant when a scroller takes space.
        if scrollerWidth > 0, outerSize.width > 0 {
            // A horizontal scroller takes height as well.
            let scrollsHorizontally = needs.minimumWidth > outerSize.width + 0.5
            let availableHeight = outerSize.height - (scrollsHorizontally ? scrollerWidth : 0)
            let fullWidth = max(outerSize.width, needs.minimumWidth)
            let height = view.sizeThatFits(ProposedViewSize(width: fullWidth, height: nil)).height
            // Hardly any tolerance: the scroll view itself shows its scroller for half a point too much.
            needs.verticalScroller = height > availableHeight + 0.01
        }
        return needs
    }

    /// The width to lay out the content with. Does not depend on whether the vertical scroller is currently shown.
    private func contentWidth(for width: CGFloat, needs: ScrollNeeds) -> CGFloat {
        let widthBesideScroller = outerSize.width - scrollerWidth
        guard needs.verticalScroller, width > widthBesideScroller, width <= outerSize.width + 0.5 else { return width }
        return min(width, max(widthBesideScroller, needs.minimumWidth))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        let needs = needs(of: view)
        // State cannot change during a layout pass; report afterwards.
        DispatchQueue.main.async { report(needs) }
        guard let width = proposal.width else { return view.sizeThatFits(proposal) }
        let used = contentWidth(for: width, needs: needs)
        var size = view.sizeThatFits(ProposedViewSize(width: used, height: proposal.height))
        // Keep the full width, so the content stays at the left side.
        size.width += width - used
        return size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let view = subviews.first else { return }
        let width = contentWidth(for: bounds.width, needs: needs(of: view))
        view.place(at: bounds.origin, anchor: .topLeading,
                   proposal: ProposedViewSize(width: width, height: bounds.height))
    }
}
