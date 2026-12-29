// InStandardOrder.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Keeps a list of factors in the standard order, also if it was saved in another order.
/// It is encoded as a plain list of factors.
@propertyWrapper
public nonisolated struct InStandardOrder: Codable, Sendable {
    public let wrappedValue: [Factors]

    public init(wrappedValue: [Factors]) {
        self.wrappedValue = Factors.inStandardOrder(wrappedValue)
    }

    public init(from decoder: Decoder) throws {
        self.init(wrappedValue: try decoder.singleValueContainer().decode([Factors].self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(wrappedValue)
    }
}
