//
//  AI Settings Setup View.swift
//  BridgeScore
//
//  Created by Marc Shearer on 24/12/2026.
//

import SwiftUI

struct AISettingsSetupView : View {
    @State var title = "AI Settings"
    @State var selectedClientId: String = Settings.current.currentAIClientId!.rawValue
    @State var selectedModel: String = Settings.current.currentAIModel!
    @State var selectedPower: String = Settings.current.currentAIPower!.rawValue
    @State var models: [(id: String, name: String)] = []
    @State var powerOptions: [AIPower] = []
    @State var apiKey: String = ""
    let id = aiSettingsSetupViewId
    
    var body: some View {
        StandardView("Layout", slideInId: id) {
            VStack(spacing: 0) {
                Banner(title: $title, bottomSpace: false)
                InsetView(color: Palette.alternate) {
                    VStack {
                        Spacer().frame(height: 50)
                        HStack(spacing: 0) {
                            Spacer().frame(width: 50)
                            LeadingText("Preferred AI Provider:")
                                .frame(width: 280)
                            MenuPicker(selected: $selectedClientId, options: AIClientId.allCases.map{$0.rawValue})
                                .palette(.background)
                                .frame(width: 200)
                                .cornerRadius(10)
                                .onChange(of: selectedClientId, initial: false) {
                                    var newClientId = AIClientId(rawValue: selectedClientId)
                                    if newClientId != Settings.current.currentAIClientId {
                                        Settings.current.currentAIClientId = newClientId
                                        selectClient(clientChanged: true)
                                    }
                                }
                            Spacer()
                        }
                        Spacer().frame(height: 50)
                        HStack(spacing: 0) {
                            Spacer().frame(width: 50)
                            LeadingText("Preferred Model:")
                                .frame(width: 280)
                            MenuPicker(selected: $selectedModel, options: models.map{$0.name})
                                .palette(.background)
                                .frame(width: 500)
                                .cornerRadius(10)
                                .onChange(of: selectedModel, initial: false) {
                                    Settings.current.currentAIModel = models.first(where: {$0.name == selectedModel})!.id
                                }
                            Spacer()
                        }
                        Spacer().frame(height: 50)
                        HStack(spacing: 0) {
                            Spacer().frame(width: 50)
                            LeadingText("Power option:")
                                .frame(width: 280)
                            MenuPicker(selected: $selectedPower, options: powerOptions.map{$0.rawValue})
                                .palette(.background)
                                .frame(width: 500)
                                .cornerRadius(10)
                                .onChange(of: selectedPower, initial: false) {
                                    Settings.current.currentAIPower = AIPower(rawValue: selectedPower)
                                }
                            Spacer()
                        }
                        .disabled(powerOptions.isEmpty)
                        Spacer().frame(height: 50)
                        HStack(spacing: 0) {
                            Spacer().frame(width: 50)
                            LeadingText("\(selectedClientId) API Key:")
                                .id(selectedClientId)
                                .frame(width: 280)
                            HStack(spacing: 0) {
                                Text(apiKey != "" ? apiKey : "Not found")
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .frame(width: 300)
                            .palette(.background, apiKey != "" ? .normal : .faint)
                            .cornerRadius(10)
                            
                            Spacer().frame(width: 50)
                            CustomButton(text: "\(apiKey != "" ? "Replace" : "Insert") From Clipboard", width: 250, height: 50, cornerRadius: 10, color: .highlightButton) {
                                pasteFromClipboard()
                            }
                            
                            Spacer()
                        }
                        Spacer().frame(height: 20)
                        HStack(spacing: 0) {
                            Spacer().frame(width: 680)
                            CustomButton(text: "Clear Key", height: 50, cornerRadius: 10, color: .enabledButton) {
                                KeychainHelper.delete(forKey: keyChainKey)
                                apiKey = ""
                            }
                            Spacer()
                        }
                        Spacer()
                    }
                    .font(defaultFont)
                }
                Spacer().frame(height: 20)
            }
            .keyboardAdaptive
            .onAppear {
                Settings.current.load()
                selectedClientId = Settings.current.currentAIClientId?.rawValue ?? AIClientId.gemini.rawValue
                selectClient(clientChanged: false)
            }
            .onDisappear {
                Settings.current.save()
            }
        }
    }
        
    func selectClient(clientChanged: Bool) {
        models = AIClient.shared.models
        powerOptions =  AIPower.allCases.filter{AIClient.shared.powerOptions.contains($0)}
        if clientChanged {
            selectedModel = models.first(where: {$0.id == Settings.current.currentAIModel})?.name ?? models.first!.name
            selectedPower = (AIClient.shared.powerOptions.first ?? .unavailable).rawValue
        } else {
            selectedModel = Settings.current.currentAIModel
            selectedPower = Settings.current.currentAIPower.rawValue
        }
        readApiKey()
    }
    
    var keyChainKey: String {
        "\(selectedClientId)_api_key"
    }
    
    func readApiKey() {
        let key = KeychainHelper.read(forKey: keyChainKey) ?? ""
        if key == "" {
            apiKey = ""
        } else {
            apiKey = "\(key.prefix(4))••••••••\(key.suffix(4))"
        }
    }
    
    func pasteFromClipboard() {
        if let key = UIPasteboard.general.string?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !key.isEmpty {
            KeychainHelper.save(key, forKey: keyChainKey)
            apiKey = "\(key.prefix(4))••••••••\(key.suffix(4))"
        }
    }
}
