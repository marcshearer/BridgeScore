//
//  Payload.swift
//  BridgeScore
//
//  Created by Marc Shearer on 21/12/2026.
//

import Foundation

struct TravellerPayload: Codable {
    var isUsersTable: Bool? = false         // Highlights the user's table
    var isTeamMatesTable: Bool? = false     // Highlights team-mates table
    var contract: String = ""               // e.g. "4S", "3NTX", "Pass"
    var declarer: String = ""               // "N", "E", "S", "W"
    var openingLead: String? = nil          // e.g. "4C"
    var tricksMade: Int = 0                 // 0...13
    var nsScore: Int = 0                    // Standardize to NS perspective so comparisons are effortless
    var nsMatchpointPercent: Decimal? = nil  // Useful for duplicate pairs
    var nsImpDifference: Decimal? = nil      // Useful for IMP/Teams events
}

struct BoardAnalysisPayload: Codable {
    var dealer: String = ""         // "N", "E", "S", "W"
    var vulnerability: String = ""  // e.g. "-", "NS", "EW", "All"
    var handsPBN: String = ""
    var scoringMethod: String = ""  // "Matchpoints" or "IMPs"
    var usersRole: String? = ""         // "Declarer", "Dummy", "Defence"
    var usersSeat: String? = ""         // "N", "E", "S", "W"
    
    // Full room traveller (includes the user's table with isUsersTable == true)
    var travellers: [TravellerPayload] = []
    
    // DDS ground truth (computed once for tALhe board)
    var optimumContract: String = ""          // e.g. "4S", "3NTX", "Pass"
    var optimumDeclarer: String = ""          // e.g. "NS", "EW"
    var optimumTricks: Int = 0                // 0...13
    var optimumNsScore: Int = 0               // e.g. 130, 420, 630
    var makeableTricks: [String : [String : Int]]? = [:]
    var tricksByOpeningLead: [Int : [String]]? = [:]
    
    // Optional online play data for the user's table
    var auction: [AuctionBid]? = nil
    var ddDivergence: [DDDivergence]? = nil
    var playData: [PlayTrick]? = nil
}

struct DDDivergence: Codable {
    var trickNumber: Int = 0       // 1...13
    var cardPlayed: String   = ""  // e.g. "KH"
    var player: String = ""        // "N", "E", "S", "W"
    var tricksBefore: Int = 0      // DDS tricks declarer could make before this card
    var tricksAfter: Int = 0       // DDS tricks declarer could make after this card
    var optimalCard: [String] = [] // Best cards according to DDS SolveBoard
}

struct AuctionBid: Codable {
    let seat: String
    let bid: String
}

struct PlayTrick: Codable {
    let trick: String
    let cards: [PlayCard]
    let wonBy: String
}

struct PlayCard: Codable {
    let seat: String
    let card: String
}
