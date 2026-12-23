//
//  Private Keys.swift
//  BridgeScore
//
//  Created by Marc Shearer on 22/12/2026.
//

import Foundation

enum Private {
    static var geminiAPIKey: String {
        guard let url = Bundle.main.url(forResource: "Private", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let key = dict["Gemini API Key"] as? String else {
            return ""
        }
        return key
    }
    
    static var claudeAPIKey: String {
        guard let url = Bundle.main.url(forResource: "Private", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let key = dict["Claude API Key"] as? String else {
            return ""
        }
        return key
    }
    
    static var openAIAPIKey: String {
        guard let url = Bundle.main.url(forResource: "Private", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let key = dict["Open AI API Key"] as? String else {
            return ""
        }
        return key
    }
}
