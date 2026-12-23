//
//  AIClaudeClient.swift
//  BridgeScore
//
//  Created by Marc Shearer on 23/12/2026.
//

import SwiftUI

@MainActor final class AIOpenAIClient : @MainActor AIClient {
    
    public var providerName: String { "Open AI (\(modelId))" }
    public var clientId: AIClientId { AIClientId.openAI }
    public let models: [String] = ["gpt-5.4-mini", "gpt-5.4"]
    
    private let host: String = "api.openai.com"
    private let modelPrefix: String = "/v1/responses"
    internal var modelId: String = AISettings.defaultModelId
    private let modelSuffix: String = ""
    private let apiKey = Private.openAIAPIKey
    internal let instructVersion = AISettings.instructVersion
    
    private var endpointUrl: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "\(modelPrefix)"
        return components.url!
    }
    
    static let shared = AIIntegration()
        
    func analyseBoard(_ payload: String, modelId: String? = nil) async throws -> (String, Bool) {
        if let modelId {
            self.modelId = modelId
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let payloadData = try encoder.encode(payload)
        let payloadJSON = String(data: payloadData, encoding: .utf8) ?? "{}"
        
        let requestBody: [String: Any] = [
            "model": modelId ?? self.modelId,
            "instructions": AISettings.instructions,
            "input": "Analyze this duplicate bridge board:\n\(payloadJSON)",
            "temperature": 0.2,
            "max_output_tokens": 1024
        ]
        
        var request = URLRequest(url: endpointUrl)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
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
