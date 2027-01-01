//
//  Card.swift
//  Contract Whist Scorecard
//
//  Created by Marc Shearer on 17/12/2016.
//  Copyright © 2016 Marc Shearer. All rights reserved.
//

import UIKit
import DDSKit

@Observable public class Card : CustomStringConvertible, CustomDebugStringConvertible, Hashable {
       
    // A simple class to hold details about a card - i.e. its rank and suit and allow that to be manipulated
    
    var suit: Suit!
    var rank: Int!
    var data: Any?
    
    init(rank: Int = 0, suit: Suit = .blank) {
        self.rank = rank
        self.suit = suit
    }
    
    public var description: String {
        return self.string
    }
    
    public var debugDescription: String {
        return self.string
    }
    
    public static func == (lhs: Card, rhs: Card) -> Bool {
        lhs.suit == rhs.suit && lhs.rank == rhs.rank
    }
    
    public func hash(into hasher: inout Hasher) {
        hasher.combine(self.suit)
        hasher.combine(self.rank)
    }
    
    public convenience init(string: String) {
        if string.count >= 2 {
            if "SHDC".contains(string.left(1)) {
                self.init(rankString: string.right(string.count - 1), suitString: string.left(1))
            } else {
                self.init(rankString: string.left(string.count - 1), suitString: string.right(1))
            }
        } else {
            self.init(fromNumber: 0)
        }
    }
    
    public convenience init(rankString: String, suitString: String) {
        let rankList = "23456789TJQKA"
        let rankString = rankString.replacingOccurrences(of: "10", with: "T")
        var rank: Int
        if let index = rankList.firstIndex(of: Character(rankString)) {
            rank = rankList.distance(from: rankList.startIndex, to: index) + 1
        } else {
            rank = 0
        }
        let suit = Suit(string: suitString)
        self.init(rank: rank, suit: suit)
    }
    
    public init(fromNumber: Int) {
        self.fromNumber(fromNumber)
    }

    public func fromNumber(_ cardNumber: Int) {
        // Convert a card number (1-52) into card
        self.rank = Int((cardNumber - 1) / 4) + 1
        self.suit = Suit(rawValue: Int((cardNumber - 1) % 4) + 1)
    }
    
    public func toNumber() -> Int {
        return ((self.rank - 1) * 4) + self.suit.rawValue
    }
    
    public var dds: PlayedCard {
        PlayedCard(suit: self.suit.dds, rank: Int32(self.rank + 1))
    }
    
    public var rankString: String {
        var rankString = ""
        switch rank {
        case 10:
            rankString = "J"
        case 11:
            rankString = "Q"
        case 12:
            rankString = "K"
        case 13:
            rankString = "A"
        default:
            rankString = "\(rank+1)"
        }
        
        return rankString
    }
    
    public var compactRankString: String {
        var rankString = ""
        switch rank {
        case 9:
            rankString = "T"
        case 10:
            rankString = "J"
        case 11:
            rankString = "Q"
        case 12:
            rankString = "K"
        case 13:
            rankString = "A"
        default:
            rankString = "\(rank+1)"
        }
        
        return rankString
    }
    
    public var string: String {
        return "\(self.rankString)\(self.suit.string)"
    }
    
    public var characters: String {
        return "\(self.rankString)\(self.suit.character)"
    }
    
    public var backCharacters: String {
        return "\(self.suit.character)\(self.rankString)"
    }
    
    public var compact: String {
        return "\(self.rankString)\(self.suit.contrast)"
    }
    
    public var colorString: AttributedString {
        return AttributedString(self.string, color: self.suit.color)
    }
    
    public var hcp: Int {
        return max(0, rank - 9)
    }
}

enum CardRank: Int, CaseIterable {
    case two = 2
    case three = 3
    case four = 4
    case five = 5
    case six = 6
    case seven = 7
    case eight = 8
    case nine = 9
    case ten = 10
    case jack = 11
    case queen = 12
    case king = 13
    case ace = 14
    
    var string: String {
        return rawValue <= 10 ? "\(rawValue)" : "\(self)".capitalized
    }
    
    var short: String {
        return rawValue <= 10 ? "\(rawValue)" : "\(self)".left(1).uppercased()
    }
}

@Observable class Hand : NSObject, NSCopying {
    
    public var cards: [Card]!
    public var handSuits: [HandSuit]!
    public var xrefSuit: [Suit : HandSuit]!
    public var xrefElement: [Suit: Int]!
    
    override init() {
        self.cards = []
        self.handSuits = []
        self.xrefSuit = [:]
        self.xrefElement = [:]
    }
    
    init(fromNumbers cardNumbers: [Int], sorted: Bool = false) {
        super.init()
        self.fromNumbers(cardNumbers)
        if sorted {
            self.sort()
        }
    }
    
    init(fromCards cards: [Card], sorted: Bool = false) {
        super.init()
        self.cards = cards
        if sorted {
            self.sort()
        }
    }
    
    public func toNumbers() -> [Int] {
        var result: [Int] = []
        for card in self.cards {
            result.append(card.toNumber())
        }
        return result
    }
    
    public func fromNumbers(_ cardNumbers: [Int]) {
        self.cards = []
        for cardNumber in cardNumbers {
            self.cards.append(Card(fromNumber: cardNumber))
        }
    }
    
    public var string: String {
        var sortedCards: [Card] = []
        var result = ""
        for handSuit in self.handSuits {
            for card in handSuit.cards {
                sortedCards.append(card)
            }
        }
        for card in sortedCards {
            let stringCard = card.string
            if result == "" {
                result = stringCard
            } else {
                result = result + " " + stringCard
            }
        }
        return result
    }
    
    public func add(card: Card, sorted: Bool = false) {
        cards.append(card)
        if let handSuit = self.xrefSuit[card.suit] {
            handSuit.cards.append(card)
        }
        if sorted {
            self.sort()
        }
    }
    
    @discardableResult public func remove(card: Card) -> Bool {
        var result = false
        
        let cardNumber = card.toNumber()
        if let index = self.cards.firstIndex(where: {$0.toNumber() == cardNumber}) {
            self.cards.remove(at: index)
            result = true
            let handSuit = self.xrefSuit[card.suit]!
            if let index = handSuit.cards.firstIndex(where: {$0.toNumber() == cardNumber}) {
                handSuit.cards.remove(at: index)
            }
        }
        return result
    }
    
    public func find(card: Card) -> (Int, Int)? {
        if let suitNumber = self.xrefElement[card.suit] {
            let cardAsNumber = card.toNumber()
            if let cardNumber = self.handSuits[suitNumber].toNumbers().firstIndex(where: {$0 == cardAsNumber}) {
                return (suitNumber, cardNumber)
            } else {
                return nil
            }
        } else {
            return nil
        }
    }
    
    public func sort() {
        var handSuits: [HandSuit] = []
        self.xrefSuit = [:]
        self.xrefElement = [:]
        
        // Create empty suits
        for _ in 1...4 {
            let handSuit = HandSuit()
            handSuits.append(handSuit)
        }
        
        // Sort hand
        self.cards = self.cards.sorted(by: { $0.toNumber() > $1.toNumber() })
        
        // Put hand in suits
        for card in self.cards {
            handSuits[card.suit.rawValue-1].cards.append(card)
        }
        
        // Remove empty suits
        for suitNumber in (1...4).reversed() {
            if handSuits[suitNumber - 1].cards.count == 0 {
                handSuits.remove(at: suitNumber - 1)
            }
        }
        
        self.handSuits = handSuits.reversed()
        self.setupXref()
        
    }
    
    private func setupXref() {
        for suitNumber in 0..<self.handSuits.count {
            self.xrefSuit[self.handSuits[suitNumber].cards.first!.suit] = self.handSuits[suitNumber]
            self.xrefElement[self.handSuits[suitNumber].cards.first!.suit] = suitNumber
        }
    }
    
    public func copy(with zone: NSZone? = nil) -> Any {
        // Copy elements rather than pointers
        let copy = Hand()
        // Copy cards
        for card in self.cards {
            copy.cards.append(card)
        }
        // Copy suits
        if self.handSuits.count > 0 {
            for handSuit in self.handSuits {
                copy.handSuits.append(handSuit.copy() as! HandSuit)
            }
        }
        // Create xref
        for (suit, element) in self.xrefElement {
            copy.xrefSuit[suit] = copy.handSuits[element]
            copy.xrefElement[suit] = element
        }
        return copy
    }
    
    public var hcp: Int {
        return cards.map{$0.hcp}.reduce(0,+)
    }
    
    public var shape: String {
        var suitLength: [Int] = []
        for suit in Suit.realSuits {
            suitLength.append(xrefSuit[suit]?.cards.count ?? 0)
        }
        return suitLength.sorted(by: {$0 > $1}).map{"\($0)"}.joined(separator: "-")
    }
}

@Observable class HandSuit: NSObject, NSCopying {
    
    public var cards: [Card]!
    
    override init() {
        cards = []
    }
    
    init(fromNumbers: [Int]) {
        cards = []
        super.init()
        for number in fromNumbers {
            self.cards.append(Card(fromNumber: number))
        }
    }
    
    public func toNumbers() -> [Int] {
        var result: [Int] = []
        for card in self.cards {
            result.append(card.toNumber())
        }
        return result
    }
    
    public func copy(with zone: NSZone? = nil) -> Any {
        // Copy elements rather than pointers
        let copy = HandSuit(fromNumbers: self.toNumbers())
        return copy
    }
}

@Observable class Deal: NSObject, NSCopying {
    
    public var hands: [Seat:Hand]!
    
    override init() {
        hands = [:]
    }
    
    convenience init(cards: String, playData: String) {
        self.init()

        var cardArray: [String] = []
        hands = [:]
        if cards == "" {
            if playData != "" {
                let data = playData.removingPercentEncoding!.components(separatedBy: "|")
                for (index, element) in data.enumerated() {
                    if element == "md" && index + 1 < data.count {
                        let handData = data[index + 1]
                        let cardData = handData.mid(2, handData.count - 1).components(separatedBy: ",")
                        cardArray = constructHand(cards: cardData[2]) + ["", "", "", ""] + constructHand(cards: cardData[0]) + constructHand(cards: cardData[1])
                        cardArray = addFourthHand(hands: cardArray, index: 1)
                    }
                }
            }
        } else {
            cardArray = cards.replacingOccurrences(of: "-", with: "").components(separatedBy: ",")
        }
        self.init(fromCards: cardArray)
    }
    
    init(fromCards: [String]) {
        hands = [:]
        super.init()
        if fromCards.count >= 16 {
            for hand in (0...3) {
                var cards: [Card] = []
                let start = hand * 4
                for suit in (0...3) {
                    if fromCards[start + suit].count > 0 {
                        for card in 0...(fromCards[start + suit].count - 1) {
                            cards.append(Card(rankString: fromCards[start + suit].mid(card,1), suitString: "SHDC".mid(suit, 1)))
                        }
                    }
                }
                hands[Seat(rawValue: hand + 1)!] = Hand(fromCards: cards, sorted: true)
            }
        }
    }
    
    public func toNumbers() -> [[Int]] {
        var result: [[Int]] = []
        for (_, hand) in self.hands {
            result.append(hand.toNumbers())
        }
        return result
    }
    
    public func toString() -> String {
        var result = "["
        for (index, (_, hand)) in self.hands.enumerated() {
            if index != 0 {
                result += ", "
            }
            result += "[\(hand.string)]"
        }
        result += "]"
        return result
    }
    
    public func copy(with zone: NSZone? = nil) -> Any {
        let copy = Deal()
        for (seat, hand) in self.hands {
            copy.hands[seat] = hand.copy() as? Hand
        }
        return copy
    }
    
    @discardableResult public func remove(card: Card) -> Bool {
        var removed: Bool = false
        for hand in hands.values {
            if !removed {
                removed = hand.remove(card: card)
            }
        }
        return removed
    }
    
    var isEmpty: Bool {
        hands.isEmpty || hands.values.allSatisfy({$0.cards.isEmpty})
    }
    
    func constructHand(cards: String) -> [String] {
        var suitData: [String] = cards.replacingOccurrences(of: "S", with: ",").replacingOccurrences(of: "H", with: ",").replacingOccurrences(of: "D", with: ",").replacingOccurrences(of: "C", with: ",").components(separatedBy: ",")
        for (index, suit) in suitData.enumerated() {
            suitData[index] = String(suit.reversed())
        }
        suitData.remove(at: 0)
        return suitData
    }
    
    func addFourthHand(hands: [String], index fourthIndex: Int) -> [String] {
        var result: [String] = hands
        for suit in 0...3 {
            result[(fourthIndex * 4) + suit] = "AKQJT98765432"
            for index in 0...3 {
                if index != fourthIndex {
                    for char in hands[(index * 4) + suit] {
                        result[(fourthIndex * 4) + suit].removeAll(where: {$0 == char})
                    }
                }
            }
        }
        return result
    }
    
    var pbn: String {
        var result = ""
        for (seatIndex, seat) in Seat.validCases.enumerated() {
            if seatIndex == Seat.validCases.indices.first {
                result += "\(seat.short):"
            }
            if let hand = hands[seat] {
                hand.sort()
                for (suitIndex,suit) in Suit.realSuits.sorted(by: {$0.rawValue > $1.rawValue}).enumerated() {
                    if let handSuit = hand.xrefSuit[suit] {
                        for card in handSuit.cards {
                            result += card.compactRankString
                        }
                    }
                    if suitIndex != Suit.realSuits.indices.max() {
                        result += "."
                    }
                }
            }
            if seatIndex != Seat.validCases.indices.last {
                result += " "
            }
        }
        return result
    }
}

@Observable class Trick : CustomStringConvertible, CustomDebugStringConvertible {
    var trickNumber: Int
    var onLead: Seat
    var cards: [Card]
    var winner: Seat
    var nsTricks: Int
    var playScores: [Int:DoubleDummyPlayScores] = [:]
    
    init(trick: Int, lead: Seat, cards: [Card], winner: Seat, nsTricks: Int) {
        self.trickNumber = trick
        self.onLead = lead
        self.cards = cards
        self.winner = winner
        self.nsTricks = nsTricks
    }
    
    func updateWinner(trumps: Suit, onLead: Seat) {
        if cards.count < 4 {
            winner = .unknown
        } else {
            var winningCard = 0
            for card in 1...3 {
                if (cards[card].suit == cards[winningCard].suit && (cards[card].rank > cards[winningCard].rank) || (cards[card].suit == trumps && cards[winningCard].suit != trumps)) {
                    winningCard = card
                }
            }
            self.winner = onLead.offset(by: winningCard)
        }
    }
    
    var description: String {
        return "Trick: \(trickNumber), Lead: \(onLead.string), Cards: \(cards), Winner: \(winner.string), N/S Tricks: \(nsTricks)"
    }
    
    var debugDescription: String {
        return description
    }
}
