//
//  Private Keys.swift
//  BridgeScore
//
//  Created by Marc Shearer on 22/12/2026.
//

import Foundation

enum Private {
    static var geminiAPIKey: String {
        valueFor(key: "Gemini API Key")
    }
    
    static var claudeAPIKey: String {
        valueFor(key:"Claude API Key")
    }
    
    static var openAIAPIKey: String {
        valueFor(key: "Open AI API Key")
    }
    
    static func valueFor(key: String) -> String {
        if let url = Bundle.main.url(forResource: "Private", withExtension: "plist"),
           let data = try? Data(contentsOf: url),
           let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
           let result = dict[key] as? String {
            return result
        } else {
            return ""
        }
    }
}
