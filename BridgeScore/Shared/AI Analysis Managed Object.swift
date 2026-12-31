//
//  AI Analysis Managed Object.swift
//  BridgeScore
//
//  Created by Marc Shearer on 22/12/2026.
//

import CoreData

@objc(AIAnalysisMO)
public class AIAnalysisMO: NSManagedObject, ManagedObject {

    public static let tableName = "AIAnalysis"
    
    @NSManaged public var scorecardId: UUID
    @NSManaged public var boardIndex16: Int16
    @NSManaged public var playerName: String
    @NSManaged public var clientId: String
    @NSManaged public var model: String
    @NSManaged public var powerRaw: String
    @NSManaged public var perspective16: Int16
    @NSManaged public var instructVersion16: Int16
    @NSManaged public var text: String
    @NSManaged public var date: Date

    convenience init() {
        self.init(context: CoreData.context)
    }
    
    public var boardIndex: Int {
        get { Int(self.boardIndex16) }
        set { self.boardIndex16 = Int16(newValue)}
    }
    
    public var instructVersion: Int {
        get { Int(self.instructVersion16) }
        set { self.instructVersion16 = Int16(newValue)}
    }
    
    public var perspective : AIPerspective {
        get { AIPerspective(rawValue: Int(perspective16))! }
        set { perspective16 = Int16(newValue.rawValue) }
    }
    
    public var power : AIPower {
        get { AIPower(rawValue: powerRaw) ?? .unavailable }
        set { powerRaw = newValue.rawValue }
    }
}
