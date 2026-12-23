//
//  Application Declarations.swift
//  BridgeScore
//
//  Created by Marc Shearer on 01/02/2025.
//

import Combine
import SwiftUI
import DDSKit

let ScorecardListViewChange = PassthroughSubject<ScorecardDetails, Never>()

public enum Responsible: Int, EnumPickerType, Identifiable {
    public var id: Int { rawValue }
    
    case opponentMinus = -3
    case luckMinus = -5
    case teamMinus = -4
    case partnerMinus = -2
    case scorerMinus = -1
    case unknown = 0
    case query = 99
    case scorerPlus = 1
    case partnerPlus = 2
    case teamPlus = 4
    case luckPlus = 5
    case opponentPlus = 3
    case blank = -99
    
    public var string: String {
        switch self {
        case .unknown, .blank:
            return ""
        case .scorerMinus, .scorerPlus:
            return "Self"
        case .partnerMinus, .partnerPlus:
            return "Partner"
        case .teamMinus, .teamPlus:
            return "Team"
        case .opponentPlus, .opponentMinus:
            return "Opps"
        case .luckPlus:
            return "Lucky"
        case .luckMinus:
            return "Unlucky"
        case .query:
            return "Discuss"
        }
    }
    
    public var full: String {
        switch self {
        case .unknown:
            return "None"
        default:
            return string
        }
    }
    
    public var short: String {
        switch self {
        case .unknown, .blank:
            return ""
        case .luckMinus:
            return "L-"
        case .scorerMinus, .partnerMinus, .opponentMinus, .teamMinus:
            return "\(string.left(1))-"
        case .scorerPlus, .partnerPlus, .opponentPlus, .teamPlus, .luckPlus:
            return "\(string.left(1))+"
        case .query:
            return "\(string.left(1))"
        }
    }
        
    public var imageName: String? {
        switch self {
        case .query:
            "person.fill.questionmark"
        default:
            nil
        }
    }
     
    public var show: String { short }
    
    public static var validCases: [Responsible] {
        let players = Scorecard.current.scorecard?.type.players ?? 2
        return allCases.filter({$0 != .blank && (players == 4 || ($0 != .teamPlus && $0 != .teamMinus)) && (players > 1 || ($0 != .partnerMinus && $0 != .partnerPlus))})
    }
    
    public var partnerInverse : Responsible {
        switch self {
        case .partnerPlus, .partnerMinus, .scorerPlus, .scorerMinus:
            Responsible(rawValue: -rawValue)!
        default:
            self
        }
    }
    
    public var teamInverse: Responsible {
        switch self {
        case .partnerPlus, .scorerPlus:
            .teamPlus
        case .partnerMinus, .scorerMinus:
            .teamMinus
        case .teamPlus:
            .scorerPlus
        case .teamMinus:
            .scorerMinus
        default:
            self
        }
    }
    
}

extension Pair {
    
    public func offset(by pairType: PairType) -> Pair {
        pairType == .we ? self : self.other
    }
}

public enum SeatPlayer: Int, Codable, CaseIterable {
    case unknown = -1
    case player = 0
    case partner = 2
    case lhOpponent = 1
    case rhOpponent = 3
    
    init(sitting: Seat, seat: Seat) {
        self.init(rawValue: sitting.offset(to: seat))!
    }
    
    var isOpponent: Bool {
        self == .lhOpponent || self == .rhOpponent
    }
    
    var offset: Int {
        rawValue
    }
    
    static var validCases: [SeatPlayer] {
        allCases.filter{$0 != .unknown}
    }
    
    var pairType: PairType {
        switch self {
        case .player, .partner:
            .we
        case .lhOpponent, .rhOpponent:
            .they
        default:
            .unknown
        }
    }
    
    static var simpleCases: [SeatPlayer] {
        [.player, .partner, .lhOpponent]
    }
    
    var suffix: String {
        switch self {
        case .player:
            "Self"
        case .partner:
            "Part"
        case .lhOpponent:
            "LhOp"
        case .rhOpponent:
            "RhOp"
        default:
            ""
        }
    }
    
    var string: String {
        switch self {
        case .player:
            "Self"
        case .partner:
            "Partner"
        case .lhOpponent:
            "LH Opp"
        case .rhOpponent:
            "RH Opp"
        default:
            ""
        }
    }
    
    var simple: String {
        switch self {
        case .player:
            "Self"
        case .partner:
            "Partner"
        case .lhOpponent, .rhOpponent:
            "Opponents"
        default:
            ""
        }
    }
}

public enum PairType: Int, Codable, CaseIterable {
    case unknown = -1
    case we = 0
    case they = 2
    
    var seatPlayers: [SeatPlayer] {
        switch self {
        case .we:
            [.player, .partner]
        case .they:
            [.lhOpponent, .rhOpponent]
        default: []
        }
    }
    
    var string: String {
        self == .unknown ? "" : "\(self)".capitalized
    }
    
    static var validCases: [PairType] {
        allCases.filter{$0 != .unknown}
    }
}

public enum SuitType: Int, CaseIterable {
    case major = 1
    case minor = 2
    case noTrumps = 3
    case unknown = 0
    
    init(suit: Suit) {
        switch suit {
        case .hearts, .spades:
            self = .major
        case .clubs, .diamonds:
            self = .minor
        default:
            self = .noTrumps
        }
    }
    
    static var validCases: [SuitType] {
        allCases.filter({$0 != .unknown})
    }
    
    var gameTricks: Int {
        switch self {
        case .noTrumps:
            Values.noTrumpGameLevel.tricks
        case .major:
            Values.majorGameLevel.tricks
        case .minor:
            Values.minorGameLevel.tricks
        default:
            0
        }
    }
    
    var string: String {
        if self == .noTrumps {
            "No Trumps"
        } else {
            "\(self)".capitalized
        }
    }
}

public enum LevelType: Int, CaseIterable {
    case passout = 0
    case partScore = 1
    case game = 2
    case smallSlam = 3
    case grandSlam = 4
    
    var slam: Bool {
        self == .smallSlam || self == .grandSlam
    }
    
    init(level: ContractLevel, suit: Suit) {
        if level == .passout {
            self = .passout
        } else if level == ContractLevel.smallSlam {
            self = .smallSlam
        } else if level == ContractLevel.grandSlam {
            self = .grandSlam
        } else {
            let gameTricks = SuitType(suit: suit).gameTricks
            if level.tricks >= gameTricks {
                self = .game
            } else {
                self = .partScore
            }
        }
    }
    
    var string: String {
        switch self {
        case .passout:
            "Pass out"
        case .partScore:
            "Part score"
        case .smallSlam:
            "Small slam"
        case .grandSlam:
            "Grand slam"
        default:
            "\(self)".capitalized
        }
    }
    
}

protocol EnumPickerDelegate {
    func enumPickerDidChange(to: Any, allowPopup: Bool)
}

extension EnumPickerDelegate {
    func enumPickerDidChange(to: Any) {
        enumPickerDidChange(to: to, allowPopup: false)
    }
}

protocol EnumPickerType : CaseIterable, Equatable {
    static var validCases: [Self] {get}
    static var allCases: [Self] {get}
    var string: String {get}
    var show: String {get}
    var short: String {get}
    var imageName: String? {get}
    var rawValue: Int {get}
    init?(rawValue: Int)
}

extension Seat : EnumPickerType, ContractEnumType {
    
    public func seatPlayer(_ seatPlayer: SeatPlayer) -> Seat {
        return self.offset(by: seatPlayer.rawValue)
    }
    
    public func seatPlayer(_ seat: Seat) -> SeatPlayer {
        return SeatPlayer(rawValue: offset(to: seat))!
    }
    
    init(dds: DDSSeat) {
        switch dds {
        case .north: self = .north
        case .east: self = .east
        case .south: self = .south
        case .west: self = .west
        }
    }
    
    var dds: DDSSeat {
        switch self {
        case .north: .north
        case .east: .east
        case .south: .south
        case .west: .west
        default: fatalError("Invalid seat")
        }
    }
    
    public var versus: [Seat] {
        if Scorecard.current.scorecard?.type.players == 1 {
            return [partner] + opponents
        } else {
            return opponents
        }
    }
}

public enum Vulnerability: Int {
    case unknown = 0
    case none = 1
    case ns = 2
    case ew = 3
    case both = 4

    init(board: Int) {
        self = Vulnerability(rawValue: (((board - 1) + ((board - 1) / 4)) % 4) + 1) ?? .unknown
    }
    
    public var ddsVulnerability : DDSVulnerability? {
        switch self {
        case .ns:   .northSouth
        case .ew:   .eastWest
        case .none:  DDSVulnerability.none
        case .both: .both
        default: nil
        }
    }
    
    public var string: String {
        switch self {
        case .unknown:
            return "?"
        case .none:
            return "-"
        case .ns:
            return "NS"
        case .ew:
            return "EW"
        case .both:
            return "All"
        }
    }
    
    public var full: String {
        switch self {
        case .none:
            "None"
        default:
            string
        }
    }
    
    public var short: String {
        switch self {
        case .unknown:
            return "?"
        case .none:
            return "-"
        case .ns:
            return "N"
        case .ew:
            return "E"
        case .both:
            return "B"
        }
    }
    
    public func isVulnerable(seat: Seat) -> Bool {
        switch seat {
        case .north, .south:
            return nsVulnerable
        case .east, .west:
            return ewVulnerable
        default:
            return false
        }
    }
    
    public var nsVulnerable: Bool {
        self == .ns || self == .both
    }

    public var ewVulnerable: Bool {
        self == .ew || self == .both
    }
}

public enum SeatVulnerability: Int {
    case unknown = 0
    case none = 1
    case we = 2
    case they = 3
    case both = 4
    
    init(boardNumber: Int, sitting: Seat) {
        let vulnerability = Vulnerability(board: boardNumber)
        var seatVulnerability = SeatVulnerability(rawValue: vulnerability.rawValue)!
        if sitting.pair != .ns {
            if vulnerability == .ns {
                seatVulnerability = .they
            } else if vulnerability == .ew {
                seatVulnerability = .we
            }
        }
        self = seatVulnerability
    }
    
    public var string: String {
        switch self {
        case .unknown:
            return "?"
        case .none:
            return "-"
        case .we:
            return "We"
        case .they:
            return "They"
        case .both:
            return "All"
        }
    }
}

public enum Values {
    case nonVulnerable
    case vulnerable
    
    init(_ vulnerable: Bool) {
        self = (vulnerable ? .vulnerable : .nonVulnerable)
    }
    
    public var gamePoints: Int { 100 }
    public var gameBonus: Int { self == .nonVulnerable ? 300 : 500 }
    public var doubledOvertrick: Int { self == .nonVulnerable ? 100 : 200}
    public var insult: Int { 50 }
    public var partScoreBonus: Int { 50 }
    public var smallSlamBonus: Int { self == .nonVulnerable ? 500 : 750 }
    public var grandSlamBonus: Int { self == .nonVulnerable ? 1000 : 1500 }
    public var firstUndertrick: Int { self == .nonVulnerable ? 50 : 100 }
    public var nextTwoDoubledUndertricks: Int { self == .nonVulnerable ? 200 : 300 }
    public var subsequentDoubledUndertricks: Int { 300 }
    public static var trickOffset: Int { 6 }
    public static var smallSlamLevel: ContractLevel { .six }
    public static var grandSlamLevel: ContractLevel { .seven }
    public static var noTrumpGameLevel: ContractLevel { .three }
    public static var majorGameLevel: ContractLevel { .four }
    public static var minorGameLevel: ContractLevel { .five }
}
