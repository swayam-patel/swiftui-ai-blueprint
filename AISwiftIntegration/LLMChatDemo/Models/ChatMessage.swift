//
//  ChatMessage.swift
//  AIIntegrationBlueprint
//
//  Domain model used by the ViewModel and View. Deliberately separate from
//  the wire-format Codable structs in LLMService.swift — the app's internal
//  representation of a message shouldn't be coupled to whatever JSON shape
//  a particular provider's API happens to use. If you swap providers, only
//  the Service's private DTOs change; this type (and everything above the
//  Service layer) stays untouched.
//

import Foundation

struct ChatMessage: Identifiable, Equatable {
    enum Role: Equatable {
        case user
        case assistant
    }

    let id: UUID
    let role: Role
    let content: String
    let timestamp: Date

    init(id: UUID = UUID(), role: Role, content: String, timestamp: Date = Date()) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = timestamp
    }
}
