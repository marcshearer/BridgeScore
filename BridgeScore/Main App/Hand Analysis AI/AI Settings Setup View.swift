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
    @State var models: [(id: String, name: String)] = []
    let id = aiSettingsSetupViewId
    
    var body: some View {
        StandardView("Layout", slideInId: id) {
            VStack(spacing: 0) {
                Banner(title: $title, bottomSpace: false)
                InsetView(color: Palette.alternate) {
                    VStack {
                        Spacer().frame(height: 50)
                        HStack {
                            Spacer().frame(width: 50)
                            LeadingText("Preferred AI Provider:")
                                .frame(width: 280)
                            MenuPicker(selected: $selectedClientId, options: AIClientId.allCases.map{$0.rawValue})
                                .palette(.background)
                                .frame(width: 200)
                                .cornerRadius(10)
                                .onChange(of: selectedClientId, initial: false) {
                                    Settings.current.currentAIClientId = AIClientId(rawValue: selectedClientId)
                                    models = AIClient.shared.models
                                    selectedModel = models.first!.name
                                }
                            Spacer()
                        }
                        Spacer().frame(height: 50)
                        HStack {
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
                models = AIClient.shared.models
                selectedModel = models.first(where: {$0.id == Settings.current.currentAIModel})?.name ?? models.first!.name
            }
            .onDisappear {
                Settings.current.save()
            }
        }
    }
}
