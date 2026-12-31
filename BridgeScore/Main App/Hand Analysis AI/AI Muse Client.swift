//
//  AI Muse Client.swift
//  BridgeScore
//
//  Created by Marc Shearer on 27/12/2026.
//

import SwiftUI

@MainActor final class AIMuseClient : @MainActor AIClientProtocol {
        
    public static var shared = AIMuseClient()
    
    public var providerName: String { "Muse (\(model))" }
    public var clientId: AIClientId { AIClientId.muse }
    public var powerOptions: [AIPower] = [] // Default first
    public let models: [(String,String)] = [("muse-spark-1.3",      "Spark"),
                                            ("muse-ember-1.1",      "Ember"),
                                            ("muse-wonder-1.0",     "Wonder")]
    
    private let host: String = "api.meta.ai"
    private let modelPrefix: String = "/v1/chat/completions"
    internal var model: String = Settings.current.currentAIModel
    private let modelSuffix: String = ""
    internal let instructVersion = AIConfig.instructVersion
    
    private var endpointUrl: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "\(modelPrefix)"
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
            "model": model ?? self.model,
            "messages": [["role": "developer",   "content": AIConfig.instructions(perspective: perspective, scorecardData: scorecardData, playerName: playerName, sitting: sitting, playerRole: playerRole)],
                         ["role": "user",        "content": "Analyze this duplicate bridge board:\n\(payloadJSON)"]],
            "reasoning_effort": "medium", 
            "max_completion_tokens": 4096
        ]
        
        var request = URLRequest(url: endpointUrl)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue("Bearer \(AIClient.apiKey)", forHTTPHeaderField: "Authorization")
                request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            let errorText = String(data: data, encoding: .utf8) ?? "Unknown Claude API error"
            return ("Error: \(errorText.trimmingCharacters(in: .whitespacesAndNewlines))", false)
        }
        
        // Parse Chat Completions response
        if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let choices = json["choices"] as? [[String: Any]] {
                if let firstChoice = choices.first {
                    if let message = firstChoice["message"] as? [String: Any] {
                        if let text = message["content"] as? String {
                            return (text.trimmingCharacters(in: .whitespacesAndNewlines), true)
                        }
                    }
                }
            }
        }
                
        return ("Error: Invalid response format", false)
    }
}
