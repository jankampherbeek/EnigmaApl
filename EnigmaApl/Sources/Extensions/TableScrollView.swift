// TableScrollView.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

/// Scroll view for a table or grid inside a screen. In an export the content is drawn completely, without scroll view.
struct TableScrollView<Content: View>: View {
    private let axes: Axis.Set
    private let content: Content

    @Environment(\.isExporting) private var isExporting

    init(_ axes: Axis.Set = .horizontal, @ViewBuilder content: () -> Content) {
        self.axes = axes
        self.content = content()
    }

    var body: some View {
        if isExporting {
            content
        } else {
            ScrollView(axes, showsIndicators: true) { content }
        }
    }
}
