//
//  AI Claude Client.swift
//  BridgeScore
//
//  Created by Marc Shearer on 23/12/2026.
//

import SwiftUI

@MainActor final class AIClaudeClient : @MainActor AIClientProtocol {
    
    public static var shared = AIClaudeClient()
    
    public var providerName: String { "Claude (\(model))" }
    public var clientId: AIClientId { AIClientId.claude }
    public var powerOptions: [AIPower] = [] // Default first
    public let models: [(String,String)] = [("claude-sonnet-4-6",           "Sonnet"),
                                            ("claude-haiku-4-5-20251001",   "Haiku")]
    
    private let host: String = "api.anthropic.com"
    private let modelPrefix: String = "/v1/messages"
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
            "max_tokens": 1024, // Required field in Claude's API
            "temperature": 0.2,
            "system": AIConfig.instructions(perspective: perspective, scorecardData: scorecardData, playerName: playerName, sitting: sitting, playerRole: playerRole),
            "messages": [
                [
                    "role": "user",
                    "content": "Analyze this duplicate bridge board:\n\(payloadJSON)"
                ]
            ]
        ]
        
        var request = URLRequest(url: endpointUrl)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue(AIClient.apiKey, forHTTPHeaderField: "x-api-key")
                request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
                request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            let errorText = String(data: data, encoding: .utf8) ?? "Unknown Claude API error"
            return ("Error: \(errorText.trimmingCharacters(in: .whitespacesAndNewlines))", false)
        }
        
        // Parse Claude response
        if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
           if let content = json["content"] as? [[String: Any]],
           let firstTextBlock = content.first(where: { ($0["type"] as? String) == "text" }),
              let text = firstTextBlock["text"] as? String {
               return (text.trimmingCharacters(in: .whitespacesAndNewlines), true)
           }
        }
        
        return ("Error: Invalid response format", false)
    }
}
