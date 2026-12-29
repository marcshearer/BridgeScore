//
//  AI Integration.swift
//  BridgeScore
//
//  Created by Marc Shearer on 21/12/2026.
//

import SwiftUI

@MainActor final class AIIntegration {
    
    static let shared = AIIntegration()

    let aiClient: AIClientProtocol
    
    init() {
        aiClient = AIClient.shared
    }
    
    func analyseBoard(_ payload: String, model: String? = nil, perspective: AIPerspective, scorecardData: Scorecard, playerName: String, sitting: Seat, playerRole: PlayerRole) async throws -> (String, Bool) {
        try await aiClient.analyseBoard(payload, model: model, perspective: perspective, scorecardData: scorecardData, playerName: playerName, sitting: sitting, playerRole: playerRole)
    }
        
    var instructVersion: Int { aiClient.instructVersion }
    
    func buildPayload(state: HandState, traveller: TravellerViewModel, deal: Deal, perspective: AIPerspective, playerName: String, sitting: Seat) async -> String? {
        // Assumes that scorecard is loaded in Scorecard.current
        var payloadJSON: String?
        var payload = BoardAnalysisPayload()
        
        let scorecard = Scorecard.current.scorecard!
        let scoreType = scorecard.type.boardScoreType
        let boardIndex = traveller.boardIndex
        let board = Scorecard.current.boards[boardIndex]!
        
        do {
            let playScores: DoubleDummyPlayScores = try await DealAnalysis().evaluatePosition(remainingDeal: deal, contract: traveller.contract, trickLeader: traveller.declarer.seatPlayer(.lhOpponent), cardsOnTable: [], optimalOnly: false)
            payload.dealer = player(seat: board.dealer, mySeat: sitting)
            payload.vulnerability = board.vulnerability.full
            payload.handsPBN = deal.pbn
            payload.scoringMethod = (scoreType == .percent ? "Matchpoints" : (scoreType == .imp ? "IMPs" : "Other"))
            payload.usersSeat = sitting.short
            payload.usersRole = (sitting == traveller.declarer ? "Declarer" : (sitting == traveller.declarer.partner ? "Dummy" : "Defence"))
            
            let travellers = Scorecard.current.travellers(board: boardIndex, session: board.session)
            
            payload.travellers = []
            for otherTraveller in travellers {
                var travellerPayload = TravellerPayload()
                travellerPayload.isUsersTable = (traveller == otherTraveller)
                travellerPayload.isTeamMatesTable = (traveller != otherTraveller && traveller.ranking(seat: sitting) == otherTraveller.ranking(seat: sitting.equivalent))
                travellerPayload.contract = otherTraveller.contract.compactCharacters
                travellerPayload.declarer = player(seat: otherTraveller.declarer, mySeat: sitting)
                travellerPayload.openingLead = otherTraveller.lead.string
                travellerPayload.tricksMade = otherTraveller.tricksMade
                travellerPayload.nsScore = otherTraveller.points(sitting: .north)
                let score = Double(otherTraveller.nsScore.toString(places: scoreType == .percent ? 1 : 0))!
                travellerPayload.nsMatchpointPercent = (scoreType == .percent ? score : nil)
                travellerPayload.nsImpDifference = (scoreType == .imp ? score : nil)
                payload.travellers.append(travellerPayload)
            }
            
            payload.optimumContract = board.optimumScore?.contract.compactCharacters ?? ""
            payload.optimumDeclarer = board.optimumScore?.declarers.first?.pair.short ?? ""
            let contractTricks = board.optimumScore?.contract.tricks ?? 0
            payload.optimumTricks = (board.optimumScore?.made ?? -contractTricks) + contractTricks
            payload.optimumNsScore = board.optimumScore?.nsPoints ?? 0
            payload.tricksByOpeningLead = tricksByOpeningLead(tricksByCard: playScores.tricksByCard)
            
            payload.makeableTricks = makeableTricks(board: board)
            
            if perspective != .wholeField {
                
                // Bidding if available
                let playData = traveller.playData
                let auction = Auction(playData: playData, sitting: sitting, dealer: board.dealer)
                if !auction.isEmpty {
                    payload.auction = []
                    var toBid = board.dealer
                    for index in 1...auction.count {
                        let (bid, _, _) = auction.element(index)
                        if let bid {
                            if bid.level == .blank && bid.double != .undoubled {
                                payload.auction!.append(AuctionBid(seat: player(seat: toBid, mySeat: sitting), bid: bid.double.characters))
                            } else if bid.level != .blank {
                                payload.auction!.append(AuctionBid(seat: player(seat: toBid, mySeat: sitting), bid: "\(bid.compactCharacters)"))
                            } else {
                                payload.auction!.append(AuctionBid(seat: player(seat: toBid, mySeat: sitting), bid: "Pass"))
                            }
                        }
                        toBid = toBid.offset(by: 1)
                    }
                }
                
                // Play if available
                let tricks = HandState.constructTricks(playData: playData, declarer: traveller.declarer, trumps: traveller.contract.suit)
                if tricks.count > 0 {
                    payload.playData = []
                    for trick in tricks {
                        var cards: [PlayCard] = []
                        for (index, card) in trick.cards.enumerated() {
                            cards.append(PlayCard(seat: player(seat: trick.onLead.offset(by: index), mySeat: sitting), card: card.characters))
                        }
                        payload.playData?.append(PlayTrick(trick: "Trick \(trick.trickNumber)", cards: cards, wonBy: player(seat: trick.winner, mySeat: sitting)))
                    }
                }
            }
            
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            if let payloadData = try? encoder.encode(payload) {
                if var json = try JSONSerialization.jsonObject(with: payloadData) as? [String: Any] {
                    if perspective == .wholeField {
                        json.removeValue(forKey: "mySeat")
                        json.removeValue(forKey: "myRole")
                        if var travellers = json["travellers"] as? [[String: Any]] {
                            for i in travellers.indices {
                                travellers[i].removeValue(forKey: "isCurrentPair")
                            }
                            json["travellers"] = travellers
                        }
                    }
                    if let payloadData = try? JSONSerialization.data(withJSONObject: json, options: [.sortedKeys]) {
                        payloadJSON = String(data: payloadData, encoding: .utf8) ?? "{}"
                    }
                }
            }
            
        } catch {
            MessageBox.shared.show("Unable to calculate tricks for leads from Double Dummy")
        }
        return payloadJSON
        
        func player(seat: Seat, mySeat: Seat) -> String {
            if perspective == .wholeField {
                return seat.short
            } else {
                var seatPlayer: String
                switch seat {
                case mySeat:
                    if mySeat == .unknown {
                        seatPlayer = ""
                    } else {
                        seatPlayer = "You"
                    }
                case mySeat.partner:
                    seatPlayer = "Partner"
                case mySeat.leftOpponent, mySeat.rightOpponent:
                    seatPlayer = "Opponent"
                default:
                    seatPlayer = ""
                }
                return "\(seat.short) (\(seatPlayer))"
            }
        }
    }
    
    func makeableTricks(board: BoardViewModel) -> [String : [String : Int]]? {
        var makeableTricks: [String : [String : Int]]? = [:]
        var nonEmpty: Bool = false
        
        for seat in Seat.validCases {
            makeableTricks?[seat.short] = [:]
            for suit in Suit.validCases {
                if let tricks = board.doubleDummy[seat]?[suit]?.tricks, tricks >= 0 {
                    makeableTricks?[seat.short]![suit.character] = tricks
                    nonEmpty = true
                }
            }
        }
        return nonEmpty ? makeableTricks : nil
    }
    
    func tricksByOpeningLead(tricksByCard: [Card:Int]) -> [Int:[String]]? {
        var tricksByOpeningLead: [Int : [String]]? = [:]
        var nonEmpty: Bool = false
        
        for tricksMade in 0...13 {
            let cards = tricksByCard.filter({$0.value == tricksMade}).map{$0.key}
            if !cards.isEmpty {
                nonEmpty = true
                let bySuits = Dictionary(grouping: cards, by: {$0.suit})
                var list: [String] = []
                for (suit, cards) in bySuits {
                    var cards = cards.sorted(by: {sortCards($0, $1)})
                    cards.append(Card(rank: 99, suit: suit!))
                    var firstCard: Card = cards.first!
                    var lastCard: Card? = nil
                    for card in cards {
                        if let lastCard, card.rank - 1 != lastCard.rank {
                            // Write the previous               list
                            var element = firstCard.backCharacters
                            if lastCard != firstCard {
                                element += "-\(lastCard.rankString)"
                            }
                            list.append(element)
                            firstCard = card
                        }
                        lastCard = card
                    }
                }
                tricksByOpeningLead?[13 - tricksMade] = list
            }
        }
        return nonEmpty ? tricksByOpeningLead : nil
    }
    
    func sortCards(_ first: Card, _ second: Card) -> Bool {
        return first.suit.rawValue < second.suit.rawValue ||
                (first.suit.rawValue == second.suit.rawValue && first.rank < second.rank)
    }
}
