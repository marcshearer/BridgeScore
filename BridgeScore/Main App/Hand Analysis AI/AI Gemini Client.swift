//
//  AIGemini Client.swift
//  BridgeScore
//
//  Created by Marc Shearer on 23/12/2026.
//

import SwiftUI

@MainActor final class AIGeminiClient : @MainActor AIClientProtocol {
    
    public static var shared = AIGeminiClient()
    
    public var providerName: String { "Gemini (\(model))" }
    public var clientId: AIClientId { AIClientId.gemini }
    public var powerOptions: [AIPower] = [.medium, .low, .high] // Default first
    public var models: [(String, String)] = [("gemini-helium",          "Helium"),
                                             ("gemini-3.8-flash",       "Flash"),
                                             ("gemini-3.5-flash-lite",  "Flash Lite")]
    
    private let host: String = "generativelanguage.googleapis.com"
    private let modelPrefix: String = "/v1beta/models/"
    internal var model: String = Settings.current.currentAIModel
    private let modelSuffix: String = ":generateContent"
    internal let instructVersion = AIConfig.instructVersion
    
    private var endpointUrl: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "\(modelPrefix)\(model)\(modelSuffix)"
        components.queryItems = [ URLQueryItem(name: "key", value: AIClient.apiKey) ]
        return components.url!
    }
        
    func analyseBoard(_ payload: String, model: String? = nil, perspective: AIPerspective, scorecardData: Scorecard, playerName: String, sitting: Seat, playerRole: PlayerRole) async throws -> (String, Bool) {
        if let model {
            self.model = model
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let payloadData = try encoder.encode(payload)
        let payloadJSON = String(data: payloadData, encoding: .utf8) ?? "{}"
        
        let requestBody: [String: Any] = [
            "system_instruction": [
                "parts": [["text": AIConfig.instructions(perspective: perspective, scorecardData: scorecardData, playerName: playerName, sitting: sitting, playerRole: playerRole)]]
            ],
            "contents": [
                [
                    "role": "user",
                    "parts": [
                        ["text": "Analyze this duplicate bridge board:\n\(payloadJSON)"]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.2, // Low temperature keeps analysis strictly factual
                "maxOutputTokens": Settings.current.currentAIPower.geminiMaxOutputTokens,
                "thinkingConfig": [
                    "thinkingBudget": Settings.current.currentAIPower.geminiThinkingBudget
                ]
            ]
        ]
        
        var request = URLRequest(url: endpointUrl)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let error = json["error"] as? [String: Any],
               let message = error["message"] as? String {
                return ("Error: \(message.trimmingCharacters(in: .whitespacesAndNewlines))", false)
            } else {
                return ("Error: Unexpected error", false)
            }
        }
        
        // Parse Gemini response
        if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
           let candidates = json["candidates"] as? [[String: Any]],
           let content = candidates.first?["content"] as? [String: Any],
           let parts = content["parts"] as? [[String: Any]],
           let text = parts.first?["text"] as? String {
            return (text.trimmingCharacters(in: .whitespacesAndNewlines), true)
        }
        
        return ("Error: Invalid response format", false)
    }
}

extension AIPower {
    
    var geminiThinkingBudget : Int {
        switch self {
        case .low:
            512
        case .medium:
            1024
        case .high:
            2048
        default:
            512
        }
    }
    
    var geminiMaxOutputTokens : Int {
        switch self {
        case .low:
            1024
        case .medium:
            2048
        case .high:
            4096
        default:
            512
        }
    }
}
