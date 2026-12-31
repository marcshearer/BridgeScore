//
//  AIClaudeClient.swift
//  BridgeScore
//
//  Created by Marc Shearer on 23/12/2026.
//

import SwiftUI

@MainActor final class AIOpenAIClient : @MainActor AIClientProtocol {
        
    public static var shared = AIOpenAIClient()
    
    public var providerName: String { "Open AI (\(model))" }
    public var clientId: AIClientId { AIClientId.openAI }
    public var powerOptions: [AIPower] = [] // Default first
    public let models: [(String,String)] = [("gpt-5.4",         "GPT"),
                                            ("gpt-5.4-mini",    "GPT Mini")]
    
    private let host: String = "api.openai.com"
    private let modelPrefix: String = "/v1/responses"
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
            "instructions": AIConfig.instructions(perspective: perspective, scorecardData: scorecardData, playerName: playerName, sitting: sitting, playerRole: playerRole),
            "input": "Analyze this duplicate bridge board:\n\(payloadJSON)",
            "temperature": 0.2,
            "max_output_tokens": 1024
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
        
        // Parse Open AI response
        if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
           let output = json["output"] as? [[String: Any]] {
            for item in output where (item["type"] as? String) == "message" {
                if let content = item["content"] as? [[String: Any]],
                   let textBlock = content.first(where: { ($0["type"] as? String) == "output_text" }),
                   let text = textBlock["text"] as? String {
                    return (text.trimmingCharacters(in: .whitespacesAndNewlines), true)
                }
            }
        }
        
        return ("Error: Invalid response format", false)
    }
}
