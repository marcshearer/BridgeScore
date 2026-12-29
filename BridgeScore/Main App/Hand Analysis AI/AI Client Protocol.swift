//
//  AI Client Protocol.swift
//  BridgeScore
//
//  Created by Marc Shearer on 23/12/2026.
//

import Foundation

protocol AIClientProtocol {
    static var shared: Self { get }
    var providerName: String { get }
    var clientId: AIClientId { get }
    var instructVersion: Int { get }
    var models: [(String, String)] { get } // (id, name)
    
    func analyseBoard(_ payload: String, model: String?, perspective: AIPerspective, partnershipSystem: PartnershipSystem?) async throws -> (String, Bool)
}

extension AIClientProtocol {
    func analyseBoard(_ payload: String, perspective: AIPerspective, partnershipSystem: PartnershipSystem?) async throws -> (String, Bool) {
        try await analyseBoard(payload, model: nil, perspective: perspective, partnershipSystem: partnershipSystem)
    }
}

@MainActor class AIClient {
    
    static var shared: AIClientProtocol {
        switch Settings.current.currentAIClientId! {
        case .gemini:
            AIGeminiClient.shared
        case .claude:
            AIClaudeClient.shared
        case .openAI:
            AIOpenAIClient.shared
        case .muse:
            AIMuseClient.shared

        }
    }
    
    static var apiKey: String {
        KeychainHelper.read(forKey: "\(shared.clientId.rawValue)_api_key") ?? ""
    }
    
}

enum AIClientId: String, CaseIterable {
    case gemini = "Gemini"
    case claude = "Claude"
    case openAI = "Open AI"
    case muse = "Muse"
}
