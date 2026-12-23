//
//  AI Client Protocol.swift
//  BridgeScore
//
//  Created by Marc Shearer on 23/12/2026.
//

import Foundation

protocol AIClient {
    var providerName: String { get }
    var clientId: AIClientId { get }
    var instructVersion: Int { get }
    var modelId: String { get }
    
    func analyseBoard(_ payload: String, modelId: String?) async throws -> (String, Bool)
}

extension AIClient {
    func analyseBoard(_ payload: String) async throws -> (String, Bool) {
        try await analyseBoard(payload, modelId: nil)
    }
}

enum AIClientId {
    case gemini
    case claude
    case openAI
}
