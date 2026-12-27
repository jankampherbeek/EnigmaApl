// InputColumnWidth.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
#if os(macOS)
import AppKit
#endif

// Gives the columns of the NavigationSplitView (sidebar, middle and right column) a good initial width for the
// screen that is opened in them, while people can always change these widths with the dividers.
// Input rows for date, time and location have a fixed width (`inputRowWidth()`) and report the width they need.
// A column (`fitsInputRows(_:)`) reports the largest of these widths; the middle column
// (`fitsInputRows(.content, measuresContent: true)`) also reports the ideal width of its whole screen, so all
// information of an input screen is visible when it is opened. The sidebar reports the width of its labels.
// `ColumnWidthFitter` moves the dividers to these widths when a screen is opened. It does so during a short period,
// while the screen is being built, and stops as soon as people drag a divider. No minimum width is kept.
// The same approach is used in EnigmaWin (InputColumn.cs).

private let inputColumnSpace = "inputColumn"

/// Space kept to the right of the widest input row, e.g. for padding and a scroller.
private let trailingMargin: CGFloat = 16

/// Space added to the ideal width of a column's content for a vertical scroller.
private let scrollerMargin: CGFloat = 16

/// An ideal width below this value does not describe the screen (e.g. a drawing that takes any width).
private let minMeaningfulWidth: CGFloat = 100

/// A column of the main NavigationSplitView.
enum FittedColumn: Hashable {
    case sidebar, content, detail
}

extension EnvironmentValues {
    /// Fits the columns of the main NavigationSplitView; set by RootView.
    @Entry var columnWidthFitter: ColumnWidthFitter? = nil
}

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

    /// Gives a list with two columns of factors the ideal width that shows their names without breaking words.
    /// A grid with flexible columns has hardly any ideal width of its own. The list can still become narrower.
    func factorGridWidth() -> some View {
        frame(idealWidth: 420)
    }

    /// Reports the width a column needs for its widest input row to the `ColumnWidthFitter`.
    /// With `measuresContent`, the column also reports the natural (ideal) width of its content,
    /// up to `maxContentWidth`, so an input screen shows all its information when it is opened.
    func fitsInputRows(_ column: FittedColumn, measuresContent: Bool = false,
                       maxContentWidth: CGFloat = 520) -> some View {
        modifier(FitsInputRows(column: column, measuresContent: measuresContent, maxContentWidth: maxContentWidth))
    }
}

private struct FitsInputRows: ViewModifier {
    let column: FittedColumn
    let measuresContent: Bool
    let maxContentWidth: CGFloat
    @Environment(\.columnWidthFitter) private var fitter
    @State private var rowsWidth: CGFloat = 0
    @State private var contentWidth: CGFloat = 0

    private var requiredWidth: CGFloat { max(rowsWidth, contentWidth) }

    func body(content: Content) -> some View {
        Group {
            if measuresContent {
                IdealWidthLayout(report: { ideal in
                    let width = ideal < minMeaningfulWidth
                        ? 0
                        : min(ideal + scrollerMargin, maxContentWidth).rounded(.up)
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
        .onChange(of: requiredWidth, initial: true) {
            fitter?.report(column, width: requiredWidth)
        }
        #if os(macOS)
        // The content does not limit how narrow the column can be dragged. Without this, a screen with fixed-width
        // parts sets a minimum width that changes while its scroll view switches to horizontal scrolling, and the
        // divider jumps back and forth during dragging. A screen that is too wide scrolls or is cut off at the right.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        // Lets the fitter find the split view of this column.
        .background(SplitViewFinder(fitter: fitter))
        #else
        // Columns cannot be resized by people here; keep them wide enough for their input.
        .frame(minWidth: requiredWidth > 0 ? requiredWidth : nil)
        #endif
    }
}

/// Lays out its content as usual, and reports the width the content would like to have when it is not limited.
private struct IdealWidthLayout: Layout {
    let report: (CGFloat) -> Void

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        // Without a height as well: a view that is laid out several times with different heights (a chart wheel) would
        // otherwise report different widths each time, and each report would start a new layout pass, without end.
        let ideal = view.sizeThatFits(.unspecified).width
        // State cannot change during a layout pass; report afterwards.
        if ideal.isFinite { DispatchQueue.main.async { report(ideal) } }
        return view.sizeThatFits(proposal)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}

// MARK: - Fitter

/// Moves the dividers of the main NavigationSplitView so each column gets the width its screen needs when that
/// screen is opened. People can drag the dividers at any time; from then on their widths are kept until another
/// screen is opened.
@MainActor
final class ColumnWidthFitter {
    /// How long after opening a screen its column follows the width the screen needs, while it is being built.
    private static let fitPeriod: TimeInterval = 1.0
    /// Smallest width left for the middle or right column when the other one is sized.
    private static let minimumColumnWidth: CGFloat = 200
    /// Width the middle column gets at least when a screen is opened, also when that screen needs less.
    private static let minimumOpeningWidth: CGFloat = 300

    private var required: [FittedColumn: CGFloat] = [:]
    private var pending: Set<FittedColumn> = []
    private var fitUntil: [FittedColumn: Date] = [:]
    private var applyScheduled = false

    #if os(macOS)
    private weak var splitView: NSSplitView?
    private var resizeObserver: NSObjectProtocol?
    private var isApplying = false
    #endif

    /// A new screen is opened in these columns; they are fitted to it.
    func screenOpened(_ columns: Set<FittedColumn>) {
        pending.formUnion(columns)
        scheduleApply()
    }

    /// The width a column needs for its current screen; 0 when the screen does not need a specific width.
    func report(_ column: FittedColumn, width: CGFloat) {
        guard required[column] != width else { return }
        required[column] = width
        scheduleApply()
    }

    private func scheduleApply() {
        guard !applyScheduled else { return }
        applyScheduled = true
        // Not during a SwiftUI update: moving a divider changes the layout.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            applyScheduled = false
            apply()
        }
    }

    private func isFitting(_ column: FittedColumn, now: Date) -> Bool {
        guard let until = fitUntil[column] else { return false }
        return now < until
    }

    /// Stops fitting the screens that are open. A screen that is opened but not yet fitted is still fitted.
    private func stopFitting() {
        fitUntil.removeAll()
    }

    #if os(macOS)
    /// Called by the columns with the split view they are shown in.
    func attach(_ splitView: NSSplitView) {
        guard splitView !== self.splitView else { return }
        if let resizeObserver { NotificationCenter.default.removeObserver(resizeObserver) }
        self.splitView = splitView
        resizeObserver = NotificationCenter.default.addObserver(
            forName: NSSplitView.didResizeSubviewsNotification, object: splitView, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.splitViewDidResize() }
        }
        scheduleApply()
    }

    /// People dragging a divider decide the widths from then on, until another screen is opened.
    private func splitViewDidResize() {
        guard !isApplying, Self.mouseIsDown else { return }
        stopFitting()
    }

    /// True while people press a mouse button, e.g. while they drag a divider or the window edge.
    private static var mouseIsDown: Bool { NSEvent.pressedMouseButtons != 0 }

    private func apply() {
        guard let splitView, splitView.window != nil else { return }
        // Never move a divider while a mouse button is pressed (dragging a divider, or clicking a navigation item);
        // try again when it is released.
        if Self.mouseIsDown {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.scheduleApply() }
            return
        }
        let now = Date()
        for column in pending { fitUntil[column] = now.addingTimeInterval(Self.fitPeriod) }
        pending.removeAll()

        let columns = splitView.arrangedSubviews
        guard columns.count >= 2 else { return }
        isApplying = true
        defer { isApplying = false }

        // Sidebar: the width of its labels.
        if !splitView.isSubviewCollapsed(columns[0]), isFitting(.sidebar, now: now),
           let width = required[.sidebar], width > 0 {
            let target = min(width, splitView.bounds.width / 3).rounded()
            if abs(columns[0].frame.width - target) >= 1 {
                splitView.setPosition(target, ofDividerAt: 0)
            }
        }

        // Middle and right column divide the remaining width.
        guard columns.count == 3 else { return }
        let contentFitting = isFitting(.content, now: now)
        guard contentFitting || isFitting(.detail, now: now) else { return }
        let content = columns[1].frame
        // Since macOS 26 the sidebar floats over the middle column: the frame of that column then starts at the
        // left side of the window, and the part below the sidebar is not visible. Use the visible part only.
        let visibleMinX = splitView.isSubviewCollapsed(columns[0])
            ? content.minX
            : max(content.minX, columns[0].frame.maxX)
        let visibleWidth = content.maxX - visibleMinX
        let total = visibleWidth + columns[2].frame.width
        guard total >= 2 * Self.minimumColumnWidth else { return }

        var width = visibleWidth
        if contentFitting {
            // A screen that does not need a specific width keeps the current width.
            let contentWidth = required[.content] ?? 0
            width = max(contentWidth > 0 ? contentWidth : visibleWidth, Self.minimumOpeningWidth)
        }
        // The right column keeps room for its input rows.
        if let detailWidth = required[.detail], detailWidth > 0, total - width < detailWidth {
            width = total - detailWidth
        }
        width = min(max(width, Self.minimumColumnWidth), total - Self.minimumColumnWidth).rounded()
        if abs(width - visibleWidth) >= 1 {
            splitView.setPosition(visibleMinX + width, ofDividerAt: 1)
        }
    }
    #else
    private func apply() {}
    #endif
}

#if os(macOS)
/// Finds the NSSplitView a column is shown in and hands it to the fitter.
private struct SplitViewFinder: NSViewRepresentable {
    let fitter: ColumnWidthFitter?

    func makeNSView(context: Context) -> FinderView { FinderView() }

    func updateNSView(_ nsView: FinderView, context: Context) {
        nsView.fitter = fitter
        nsView.attachIfPossible()
    }

    final class FinderView: NSView {
        weak var fitter: ColumnWidthFitter?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            attachIfPossible()
        }

        func attachIfPossible() {
            guard window != nil, let fitter else { return }
            var current = superview
            while let view = current {
                if let splitView = view as? NSSplitView {
                    fitter.attach(splitView)
                    return
                }
                current = view.superview
            }
        }
    }
}
#endif
