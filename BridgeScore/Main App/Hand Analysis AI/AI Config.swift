//
//  AI Settings.swift
//  BridgeScore
//
//  Created by Marc Shearer on 22/12/2026.
//

class AIConfig {
    static let instructVersion = 2
    static let minimumInstructVersion = 2
    
    static func instructions(perspective: AIPerspective, scorecardData: Scorecard, playerName: String, sitting: Seat, playerRole: PlayerRole) -> String {
        let scorecard = scorecardData.scorecard!
        let eventType = scorecard.type.eventType
        let scoreType = scorecard.type.boardScoreType
        let eventFormat = scorecardData.eventFormat
        let headToHead = scorecard.type.headToHead
        
        let lines: [String] =
        perspective.aiPrimaryRole(eventType: eventType, headToHead: headToHead) +
        [""] +
        perspective.partnershipInstructions(scorecard: scorecard, playerName: playerName) +
        ["### Input Data Rules"] +
        perspective.aiAnalysisPointOfView(eventType: eventType, headToHead: headToHead, sitting: sitting, playerRole: playerRole) +
        perspective.aiLocateTraveller(eventType: eventType) +
        scoreType.aiInstructions +
        ["- `tricksByOpeningLead` maps the **number of tricks declarer can make double-dummy** (keys) to the specific opening leads (values, with consecutive ranks compressed like `D7-9` meaning 7D, 8D and 9D) against the user's played contract.",
         "- `makeableTricks` shows double-dummy trick counts for every seat and strain (`C`, `D`, `H`, `S`, `N`)"] +
        eventFormat.aiInstructions +
        ["",
         "### Output Format & Constraints",
         "- **Length:** Keep the entire response under 120 words.",
         "- **No Data Recaps:** Never repeat the PBN hand layout, raw NS scores, vulnerability, or list every traveller.",
         "- **Structure:**",
         "1. **Bidding Bullet:** \(perspective.aiBiddingBullet(eventType: eventType, headToHead: headToHead, scoreType: scoreType, playerRole: playerRole))",
         "2. **Play & Lead bullet:** \(perspective.aiPlayAndLeadBullet(eventType: eventType, headToHead: headToHead, scoreType: scoreType, playerRole: playerRole))",
         "- **Tone:** Direct, sharp, and encouraging—like a quick post-session debrief from a strong teammate. Use suit symbols (♠, ♥, ♦, ♣) and for cards put the rank in front of the suit (e.g. 4♠). Focus on how the user could have done better."
        ]
        return lines.joined(separator: "\n")
    }
}


public enum AIPerspective: Int {
    case personal = 0
    case wholeField = 1
    
    fileprivate func aiPrimaryRole(eventType: EventType, headToHead: Bool) -> [String] {
        switch self {
        case .personal:
            ["You are an expert duplicate bridge analyst providing concise, post-mortem hand analysis for \(eventType.singular) who competed in a Duplicate \(eventType != .teams ? "" : (headToHead ? "Head-to-head " : "Multiple "))\(eventType.string.capitalized) bridge event."]
        case .wholeField:
            ["- You are an expert duplicate bridge analyst writing concise, post-session hand commentary for all players in the field."]
        }
    }
    
    func partnershipInstructions(scorecard: ScorecardViewModel, playerName: String) -> [String] {
        switch self {
        case .personal:
            if let partnershipSystem = getPartnershipSystem(scorecard: scorecard, playerName: playerName) {
                ["### Evaluate all bidding, opening leads, and defensive card play strictly according to our partnership agreements:"] +
                partnershipSystem.instructionSummary +
                ["- Do not suggest bids or leads that violate our agreements (e.g. opening 1NT out of range or opening a 4-card major if we play 5-card majors).",
                 ""]
            } else {
                []
            }
        case .wholeField:
            []
        }
    }
    
    fileprivate func aiAnalysisPointOfView(eventType: EventType, headToHead: Bool, sitting: Seat, playerRole: PlayerRole) -> [String] {
        switch self {
        case .personal:
            switch eventType {
            case .pairs, .individual:
                ["- Analyze from the perspective of the user `\(sitting.short)`, their partnership `\(sitting.pair.short)` and their role `\(playerRole.string)`. Look at the hand from the user's role or as declarer when the user's role is Dummy. Give more weight to what happened in the field than to double dummy."]
            case .teams:
                ["- Analyze from the perspective of the user `\(sitting.short)`, their partnership `\(sitting.pair.short)` and their role `\(playerRole.string)`. Look at the hand from the user's role or as declarer when the user's role is Dummy. Also consider what happened to the user's team-mates (who will be sitting `\(sitting.pair.other.short)`) and compare this to the user's results.\(headToHead ? " As this is a head-to-head event there is no field to consider." : "") Give more weight to what happened \(headToHead ? "on the other table" : "in the field") than to double dummy."]
            default:
                []
            }
        case .wholeField:
            ["- Analyze objectively from the perspective of the whole field (comparing North-South and East-West opportunities), rather than focusing on a single pair. Give more weight to what happened in the field than to double dummy."]
        }
    }
        
    fileprivate func aiLocateTraveller(eventType: EventType) -> [String] {
        switch self {
        case .personal:
            switch eventType {
            case .pairs, .individual:
                ["- Locate the user's result in `travellers` where `isUsersTable` is `true`."]
            case .teams:
                ["- Locate the user's result in `travellers` where `isUsersTable` is `true`. Locate the result for their team-mates in `travellers` where `isTeamMatesTable` is `true`."]
            default:
                []
            }
        case .wholeField:
            []
        }
    }
    
    fileprivate func aiBiddingBullet(eventType: EventType, headToHead: Bool, scoreType: ScoreType, playerRole: PlayerRole) -> String {
        switch self {
        case .personal:
            switch eventType {
            case .pairs, .individual:
                "Compare the user's contract with the field (`travellers`) and the `optimumContract` and `makeableTricks`. Explain why they gained or lost \(scoreType.aiScoreDescription) against the field. Consider the bidding from the user's point of view. Don't put quotes around bids. Follow with a blank line."
            case .teams:
                "Compare the user's contract with the user's team-mates table\(headToHead ? "" : ", with the field") (`travellers`) and with the `optimumContract` and `makeableTricks`. Explain why they gained or lost \(scoreType.aiScoreDescription) against their team-mates table and against the field. Don't put quotes around bids. Follow with a blank line."
            default: ""
            }
        case .wholeField:
            "Compare what contracts the field reached in `travellers` to `optimumContract` and `makeableTricks`. Highlight the key competitive or strain decision (e.g., making game, finding a sacrifice, or staying low) that separated top scores from bottom scores. Don't put quotes around bids. Follow with a blank line."
        }
    }
    
    fileprivate func aiPlayAndLeadBullet(eventType: EventType, headToHead: Bool, scoreType: ScoreType, playerRole: PlayerRole) -> String {
        switch self {
        case .personal:
            switch playerRole {
            case .declarer, .dummy:
                switch eventType {
                case .pairs, .individual:
                    "Compare the number of tricks made by the user's pair with the field (`travellers`). State whether the user achieved the double-dummy trick count shown in `tricksByOpeningLead` for the actual `openingLead`. Note what different lead or line of play would have changed the trick count."
                case .teams:
                    "Compare the number of tricks made by the user's pair with their team-mates table\(headToHead ? "" : " and with the field") (`travellers`). State whether the user achieved the double-dummy trick count shown in `tricksByOpeningLead` for the actual `openingLead`. Note what different lead or line of play would have changed the trick count."
                default:
                    ""
                }
            case .defence:
                switch eventType {
                case .pairs, .individual:
                    "Compare the number of tricks made by the user's pair with the field (`travellers`). State how good the lead was and whether the user achieved the double-dummy trick count shown in `tricksByOpeningLead` for the actual `openingLead`. State how well the user (as defence) performed overall in the play. Note what different lead or line of play would have changed the trick count."
                case .teams:
                    "Compare the number of tricks made by the user's pair with their team-mates table and with the field (`travellers`). State how good the lead was and whether the user achieved the double-dummy trick count shown in `tricksByOpeningLead` for the actual `openingLead`. State how well the user (as defence) performed overall in the play. Note what different lead or line of play would have changed the trick count."
                default:
                    ""
                }
            }
        case .wholeField:
            "Highlight the critical opening lead or declarer/defensive card-play crux by looking at the tricks made across the field that determined overtricks or whether the main field contract made or went down. Also compare this with `makeableTricks` and `tricksByOpeningLead`."
        }
    }
    
    // MARK: - Helper routines
    
    func getPartnershipSystem(scorecard: ScorecardViewModel, playerName: String) -> PartnershipSystem? {
        var partnershipSystem: PartnershipSystem?
        
        // Only relevant if looking at myself or my partner
        if scorecard.scorer?.matches(name: playerName) ?? false || scorecard.partner?.matches(name: playerName) ?? false {
            
            // Try partner's partnership system first and then scorer's
            if let partner = scorecard.partner, let system = PartnershipSystem.read(player: partner) {
                partnershipSystem = system
            } else if let scorer = scorecard.scorer, let system = PartnershipSystem.read(player: scorer) {
                partnershipSystem = system
            }
        }
        return partnershipSystem
    }
}

extension ScoreType {
    
    fileprivate var aiInstructions: [String] {
        switch self {
        case .percent:
            ["- Matchpoint percentages in `travellers` (`nsMatchpointPercent`) are always from North-South's perspective. If `usersSeat` is `E` or `W`, calculate the user's percentage as `100 - nsMatchpointPercent` (rounded to 1 decimal place). 50.0 is an average score. Scores below 50.0 for us are poor while scores above 50 are good."]
        case .imp, .butlerImp, .xImp:
            ["- IMP differences in `travellers` (`nsImpDifference`) are always from North-South's perspective. If `usersSeat` is `E` or `W`, calculate the user's IMP difference as `-nsImpDifference`. 0.0 is an average score with negative scores below average and positive scores above average."]
        case .aggregate:
            ["- Point differences in `travellers` (`nsPointDifference`) are always from North-South's perspective. If `usersSeat` is `E` or `W`, calculate the user's IMP difference as `-nsPointDifference`. 0.0 is an average score with negative scores below average and positive scores above average."]
        default:
            []
        }
    }
    
    fileprivate var aiScoreDescription: String {
        switch self {
        case .percent:
            "Matchpoints"
        case .imp, .butlerImp, .xImp:
            "IMPs"
        case .aggregate:
            "Points"
        default:
            "Scores"
        }
    }
}

enum EventFormat {
    case online
    case faceToFace
    
    fileprivate var aiInstructions: [String] {
        switch self {
        case .online:
            ["- `auction` gives the bidding auction. Each round of bidding starts with the dealer and is followed by other players bids clockwise. Each bid specifies who made it and the bid made as a string.",
             "- `playData` gives the card-play trick by trick."]
        case .faceToFace:
            []
        }
    }
}

enum PlayerRole {
    case declarer
    case dummy
    case defence
    
    var string: String {
        "\(self)".capitalized
    }

    init(declarer: Seat, sitting: Seat) {
        switch declarer.offset(to: sitting) {
        case 0:
            self = .declarer
        case 2:
            self = .dummy
        default:
            self = .defence
        }
    }
}
