//
//  Partnership System.swift
//  BridgeScore
//
//  Created by Marc Shearer on 29/12/2026.
//

import Foundation

struct PartnershipSystem: Codable, Equatable {
    var baseSystem: String = "Acol"
    var majorLength: String = "4-card majors"
    var shortSuit: String = ""
    var oneNT: String = "12-14"
    var twoNT: String = "20-22"
    
    var twoClubs: String = "Strong (23+ or 9+ playing tricks)"
    var twoDiamonds: String = "Weak (6 cards, 6-10 HCP)"
    var twoHearts: String = "Weak (6 cards, 6-10 HCP)"
    var twoSpades: String = "Weak (6 cards, 6-10 HCP)"
    
    var conventions: String = "Stayman, Red-suit Transfers, RKCB 3041, Takeout & Negative Doubles, Unassuming Cue Bids"
    
    var leadsVsNT: String = "4th highest, top of sequence"
    var leadsVsSuit: String = "Top of sequence/doubleton, MUD from 3 small"
    var attitudeSignal: String = "Standard (high encourages)"
    var countSignal: String = "Standard (high-low = even)"
    var discards: String = "Odd Encourage - Even McKenney"
    
    var extraNotes: String = ""
    
    var instructionSummary: String {
        var lines = [
            "- Base System: \(baseSystem) \(shortSuit) (\(majorLength)), 1NT: \(oneNT), 2NT: \(twoNT).",
            "- 2-Level Openings: 2♣ \(twoClubs); 2♦ \(twoDiamonds); 2♥ \(twoHearts); 2♠ \(twoSpades).",
            "- Conventions: \(conventions).",
            "- Defence: Leads vs NT (\(leadsVsNT)), vs Suit (\(leadsVsSuit)); Attitude: \(attitudeSignal); Count: \(countSignal); Discards: \(discards)."
        ]
        if !extraNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("- Extra Partnership Agreements: \(extraNotes)")
        }
        return lines.joined(separator: "\n")
    }
    
    // MARK: - Presets
    
    static let standardAcol = PartnershipSystem()
    
    static let benjiAcol = PartnershipSystem(
        baseSystem: "Benji Acol",
        majorLength: "4-card majors",
        shortSuit: "",
        oneNT: "12-14",
        twoNT: "20-22",
        twoClubs: "Strong (8+ playing tricks / 19-22 balanced)",
        twoDiamonds: "Game Force (any distribution / 23+ balanced)",
        twoHearts: "Weak (6 cards, 6-10 HCP)",
        twoSpades: "Weak (6 cards, 6-10 HCP)"
    )
    
    static let fiveCardMajors = PartnershipSystem(
        baseSystem: "Strong & 5",
        majorLength: "5-card majors",
        shortSuit: "Short Club",
        oneNT: "15-17",
        twoNT: "20-21",
        twoClubs: "Strong (22+ HCP or 9+ playing tricks)",
        twoDiamonds: "Weak (6 cards, 6-10 HCP)",
        twoHearts: "Weak (6 cards, 6-10 HCP)",
        twoSpades: "Weak (6 cards, 6-10 HCP)",
        conventions: "2/1 Game Force, 1NT Forcing, Stayman, Jacoby Transfers, 4th Suit Forcing, RKCB 1430, Negative Doubles",
        leadsVsNT: "4th highest, top of sequence",
        leadsVsSuit: "2nd or 4th best, top of sequence",
        attitudeSignal: "Reverse (low encourages)",
        countSignal: "Reverse (low-high = even)",
        discards: "Reverse Attitude"
    )
    
    static func read(player: PlayerViewModel) -> PartnershipSystem? {
        var partnershipSystem: PartnershipSystem?
        if let data = UserDefaults.standard.data(forKey: partnershipSystemKey(player: player)), let decoded = try? JSONDecoder().decode(PartnershipSystem.self, from: data) {
            partnershipSystem = decoded
        }
        return partnershipSystem
    }
    
    static func save(player: PlayerViewModel, partnershipSystem: PartnershipSystem) {
        if let data = try? JSONEncoder().encode(partnershipSystem) {
            UserDefaults.standard.set(data, forKey: partnershipSystemKey(player: player))
        }
    }
    
    static func remove(player: PlayerViewModel) {
            UserDefaults.standard.removeObject(forKey: partnershipSystemKey(player: player))
    }
    
    static func partnershipSystemKey(player: PlayerViewModel) -> String {
        "partnershipSystem-\(player.playerId)"
    }
}

