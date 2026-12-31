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
    var powerOptions: [AIPower] { get }
    var models: [(String, String)] { get } // (id, name)
    
    func analyseBoard(_ payload: String, model: String?, perspective: AIPerspective, scorecardData: Scorecard, playerName: String, sitting: Seat, playerRole: PlayerRole) async throws -> (String, Bool)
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

public enum AIPower : String, CaseIterable {
    case low = "Low"
    case medium = "Medium"
    case high = "High"
    case unavailable = "Unavailable"
}
