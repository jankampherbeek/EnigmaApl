// PreNatalAspectSelectionSheet.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

private func t(_ key: String) -> String {
    NSLocalizedString(key, tableName: "PreNatal", bundle: .main, comment: "")
}

struct PreNatalAspectSelectionSheet: View {
    @EnvironmentObject private var model: PreNatalModel
    @Environment(\.dismiss) private var dismiss

    @State private var selected: Set<Aspects>

    init(currentSelection: [Aspects]) {
        _selected = State(initialValue: Set(currentSelection))
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(t(PreNatalKeys.aspectSelTitle))
                .font(.headline)
                .padding()

            Divider()

            List(Aspects.allCases, id: \.self) { aspect in
                Toggle(isOn: Binding(
                    get: { selected.contains(aspect) },
                    set: { on in if on { selected.insert(aspect) } else { selected.remove(aspect) } }
                )) {
                    HStack(spacing: 8) {
                        Text(GlyphSelector.getGlyphForAspect(aspect))
                            .font(.custom("EnigmaAstrology3", size: 20))
                            .frame(width: 28)
                        Text(NSLocalizedString(aspect.rbKey, comment: ""))
                        Spacer()
                        Text(DecimalFormat.fixed(aspect.angle, 2) + "°")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Divider()

            HStack {
                Button(SharedText.cancel) { dismiss() }
                Spacer()
                Button(t(PreNatalKeys.selectionDone)) {
                    model.selectedAspects = Aspects.allCases.filter { selected.contains($0) }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 360, minHeight: 480)
    }
}
