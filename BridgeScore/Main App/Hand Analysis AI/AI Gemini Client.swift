//
//  AIGemini Client.swift
//  BridgeScore
//
//  Created by Marc Shearer on 23/12/2026.
//

import SwiftUI

@MainActor final class AIGeminiClient : @MainActor AIClient {
   
    
    public var providerName: String { "Gemini (\(modelId))" }
    public var clientId: AIClientId { AIClientId.gemini }
    public let models: [String] = ["gemini-3.5-flash-lite", "gemini-3.8-flash", "gemini-helium"]
    
    
    private let host: String = "generativelanguage.googleapis.com"
    private let modelPrefix: String = "/v1beta/models/"
    internal var modelId: String = AISettings.defaultModelId
    private let modelSuffix: String = ":generateContent"
    private let apiKey = Private.geminiAPIKey
    internal let instructVersion = AISettings.instructVersion
    
    
    private var endpointUrl: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "\(modelPrefix)\(modelId)\(modelSuffix)"
        components.queryItems = [ URLQueryItem(name: "key", value: apiKey) ]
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
            "system_instruction": [
                "parts": [["text": AISettings.instructions]]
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
                "maxOutputTokens": 2048,
                "thinkingConfig": [
                    "thinkingBudget": 512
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
