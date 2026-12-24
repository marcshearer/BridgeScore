    //
    //  Settings.swift
    //  BridgeScore
    //
    //  Created by Marc Shearer on 29/04/2019.
    //  Copyright © 2019 Marc Shearer. All rights reserved.
    //

    import SwiftUI

    @Observable class Settings {
        
        var currentAIClientId: AIClientId!
        var currentAIModel: String!

        static public var current =  Settings(load: true)
        
        init(load: Bool = false) {
            if load {
                self.load()
            }
        }
            
        public func copy() -> Settings {
            let copy = Settings()
            copy.copy(from: self)
            return copy
        }
        
        public func copy(from: Settings) {
            self.currentAIClientId = from.currentAIClientId
            self.currentAIModel = from.currentAIModel
        }
        
        public func load() {
            self.currentAIClientId = AIClientId(rawValue: UserDefault.settingsCurrentAIClientId.string)
            self.currentAIModel = UserDefault.settingsCurrentAIModel.string
        }
        
        public func save() {
            UserDefault.settingsCurrentAIClientId.set(self.currentAIClientId.rawValue)
            UserDefault.settingsCurrentAIModel.set(self.currentAIModel)
        }
    }
