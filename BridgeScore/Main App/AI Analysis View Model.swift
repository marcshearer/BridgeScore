//
//  AI Analysis View Model.swift
//  BridgeScore
//
//  Created by Marc Shearer on 22/12/2026.
//

import SwiftUI
import CoreData

public class AIAnalysisViewModel : ObservableObject {

    // Properties in core data model
    @Published private(set) var scorecard: ScorecardViewModel
    @Published public var boardIndex: Int
    @Published public var playerName: String
    @Published public var clientId: String = ""
    @Published public var model: String = ""
    @Published public var power: AIPower = .unavailable
    @Published public var perspective: AIPerspective = .personal
    @Published public var instructVersion: Int = 0
    @Published public var text: String = ""
    @Published public var date: Date = Date()
    
    // Linked managed objects - should only be referenced in this and the Data classes
    @Published internal var aiAnalysisMO: AIAnalysisMO?
       
    // Check if view model matches managed object
    public var changed: Bool {
        var result = false
        if let mo = self.aiAnalysisMO {
            if self.scorecard.id != mo.scorecardId ||
                self.boardIndex != mo.boardIndex ||
                self.playerName != mo.playerName ||
                self.clientId != mo.clientId ||
                self.model != mo.model ||
                self.instructVersion != mo.instructVersion ||
                self.power != mo.power ||
                self.perspective != mo.perspective ||
                self.text != mo.text ||
               self.date != mo.date {
                    result = true
            }
        } else {
            result = true
        }
        return result
    }
    
    init(scorecard : ScorecardViewModel, boardIndex: Int, playerName: String) {
        self.scorecard = scorecard
        self.boardIndex = boardIndex
        self.playerName = playerName
    }
    
    convenience init(scorecard : ScorecardViewModel, boardIndex: Int, playerName: String, clientId: String, model: String, power: AIPower, perspective: AIPerspective, instructVersion: Int, text: String) {
        self.init(scorecard: scorecard, boardIndex: boardIndex, playerName: playerName)
        self.clientId = clientId
        self.model = model
        self.power = power
        self.perspective = perspective
        self.instructVersion = instructVersion
        self.text = text
        self.date = Date()
        self.revert()
    }
    
    public convenience init(scorecard: ScorecardViewModel, aiAnalysisMO: AIAnalysisMO) {
        self.init(scorecard: scorecard, boardIndex: aiAnalysisMO.boardIndex, playerName: aiAnalysisMO.playerName, clientId: aiAnalysisMO.clientId, model: aiAnalysisMO.model, power: aiAnalysisMO.power, perspective: aiAnalysisMO.perspective, instructVersion: aiAnalysisMO.instructVersion, text: aiAnalysisMO.text)
        self.aiAnalysisMO = aiAnalysisMO
        self.revert()
    }
        
    private func revert() {
        if let mo = self.aiAnalysisMO {
            if let scorecard = MasterData.shared.scorecard(id: mo.scorecardId) {
                self.scorecard = scorecard
            }
            self.boardIndex = mo.boardIndex
            self.perspective = mo.perspective
            self.playerName = mo.perspective == .wholeField ? "" : mo.playerName
            self.clientId = mo.clientId
            self.model = mo.model
            self.power = mo.power
            self.instructVersion = mo.instructVersion
            self.text = mo.text
            self.date = mo.date
        }
    }
    
    public func copy(from: AIAnalysisViewModel) {
        self.scorecard = scorecard
        self.boardIndex = from.boardIndex
        self.perspective = from.perspective
        self.playerName = from.perspective == .wholeField ? "" : from.playerName
        self.clientId = from.clientId
        self.model = from.model
        self.power = from.power
        self.instructVersion = from.instructVersion
        self.text = from.text
    }
    
    public func updateMO() {
        self.aiAnalysisMO!.scorecardId = self.scorecard.scorecardId
        self.aiAnalysisMO!.boardIndex = self.boardIndex
        self.aiAnalysisMO!.perspective = self.perspective
        self.aiAnalysisMO!.playerName = (self.perspective == .wholeField ? "" : self.playerName)
        self.aiAnalysisMO!.clientId = self.clientId
        self.aiAnalysisMO!.model = self.model
        self.aiAnalysisMO!.power = self.power
        self.aiAnalysisMO!.instructVersion = self.instructVersion
        self.aiAnalysisMO!.text = self.text
        self.aiAnalysisMO!.date = self.date
    }
    
    public func save() {
        if Scorecard.current.match(scorecard: self.scorecard) {
            Scorecard.current.save(aiAnalysis: self)
        }
    }
    
    public func insert() {
        if Scorecard.current.match(scorecard: self.scorecard) {
            Scorecard.current.insert(aiAnalysis: self)
        }
    }
    
    public func remove() {
        if Scorecard.current.match(scorecard: self.scorecard) {
            Scorecard.current.remove(aiAnalysis: self)
        }
    }
    
    
    public var isNew: Bool {
        return self.aiAnalysisMO == nil
    }
}
