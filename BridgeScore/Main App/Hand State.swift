//
//  Hand State.swift
//  BridgeScore
//
//  Created by Marc Shearer on 20/12/2026.
//

import SwiftUI
import DDSKit

@MainActor @Observable class HandState {
    var trickNumber = 0
    var deal = Deal()
    var sitting: Seat = .unknown
    var tricks: [Trick] = []
    var havePlay: Bool = false // Detects if had play from playData before double dummy replaced it
    var visible = Array(repeating: false, count: 4)
    var cardsPlayed = 0
    var animateTrick: Bool = false
    var showClaim = false
    var bidAnnounce = ""
    var contract = Contract()
    var declarer = Seat.unknown
    var lead = Card()
    var tricksMade: Int = 0
    
    // AI analysis
    var inAIAnalysis = false
    var updatingAI = false
    
    // Double dummy
    var inDoubleDummy = false
    var ddAnalysis = DealAnalysis()
    var ddManualAdjustments: Int = 0
    var ddDiverged: DDDiverged? = nil
    var ddChangeId = UUID()             // Used to trigger an update to the DD grid view
    var ddState: DDState = .inactive {
            didSet { if ddState == .needsRecalculate && oldValue != .needsRecalculate { ddRecalculate += 1 }}
        }
    var ddRecalculate : Int = 0
    var ddSelected: Card? = nil
        
    // MARK: - Helper variables / functions to combine trick numbers and cards played to total cards played etc
    
    func getCardsPlayed(trickNumber: Int, cardsPlayed: Int) -> Int {
        (max(0, min(tricks.count, trickNumber) - 1) * 4) + max(0, min(cardsPlayed, (trickNumber == tricks.count ? (tricks.last?.cards.count) ?? 0 : 4)))
    }
    
    var totalCardsPlayed: Int {
        get { getCardsPlayed(trickNumber: trickNumber, cardsPlayed: cardsPlayed) }
        set {
            if newValue == 0 {
                trickNumber = 0
                cardsPlayed = 0
            } else if newValue == 53 {
                trickNumber = 13
                cardsPlayed = 4
            } else {
                trickNumber = ((newValue - 1) / 4) + 1
                cardsPlayed = (newValue - 1) % 4
            }
        }
    }
    
    var maxCards: Int { tricks.map({ $0.cards.count }).reduce(0,+)}
    
    var onLead : Seat {
        get { tricks.count > 0 && (trickNumber < tricks.count || (trickNumber == tricks.count && cardsPlayed < 4)) ? tricks[max(0, trickNumber - (cardsPlayed == 4 ? 0 : 1))].onLead : .unknown }
        set { }
    }
    
    var toPlay : Seat {
        get { onLead.offset(by: cardsPlayed) }
        set { }
    }
    
    var claimIsShown: Bool {
        return (trickNumber >= tricks.count || (trickNumber == tricks.count - 1 && tricks[trickNumber].cards.count < 3))
    }
    
    var madeString: String {
        contract.level == .passout ? "" : Scorecard.madeString(made: tricksMade - contract.level.tricks)
    }
    
    var nextCard: Card? {
        // Get next card to be played for current trick number and cards played
        let trickNumber = max(0, trickNumber - (cardsPlayed == 4 ? 0 : 1))
        let cardNumber = (cardsPlayed == 4 ? 0 : cardsPlayed)
        if inDoubleDummy && ddState == .ready && (trickNumber < tricks.count || (trickNumber == tricks.count && cardsPlayed <= 3)) {
            return tricks[trickNumber].cards[cardNumber]
        } else {
            return nil
        }
    }
    
    // MARK: Extract key state values and play from a traveller
    
    func update(from traveller: TravellerViewModel) {
        // Sets values outside double dummy
        inDoubleDummy = false
        inAIAnalysis = false
        contract = traveller.contract
        declarer = traveller.declarer
        tricksMade = traveller.tricksMade
        trickNumber = 0
        ddDiverged = nil
        constructTricks(playData: traveller.playData, declarer: declarer, trumps: contract.suit)
    }
    
    func constructTricks(playData: String, declarer: Seat, trumps: Suit) {
        // Construct tricks from play data
        
        tricks = HandState.constructTricks(playData: playData, declarer: declarer, trumps: trumps)
        setTricks()
    }
    
    static func constructTricks(playData: String, declarer: Seat, trumps: Suit) -> [Trick] {
        // Construct tricks from play data
        
        let data = playData.removingPercentEncoding!.components(separatedBy: "|")
        var tricks: [Trick] = []
        var nsTricks = 0
        var cards: [Card] = []
        
        func saveLast() {
            if let last = tricks.last {
                if !cards.isEmpty {
                    last.cards = cards
                    last.updateWinner(trumps: trumps, onLead: last.onLead)
                    if last.winner.pair == .ns {
                        nsTricks += 1
                    }
                    last.nsTricks = nsTricks
                }
            }
        }
        
        if playData != "" {
            for (index, element) in data.enumerated() {
                if element == "pc" && index + 1 < data.count {
                    let played = data[index + 1]
                    if tricks.count == 0 || cards.count == 4 {
                        saveLast()
                        let lead = tricks.last?.winner ?? declarer.leftOpponent
                        tricks.append(Trick(trick: tricks.count + 1, lead: lead, cards: cards, winner: .unknown, nsTricks: 0))
                        cards = []
                    }
                    cards.append(Card(rankString: played.right(1), suitString: played.left(1)))
                }
            }
            saveLast()
        }
        return tricks
    }
    
    func setTricks() {
        // Write the sequence in which each card was played back to the data field in the card
        if !deal.hands.isEmpty {
            for hand in deal.hands.values {
                for card in hand.cards {
                    if let trickNumber = tricks.firstIndex(where: {$0.cards.contains(card)}) {
                        let trick = tricks[trickNumber]
                        let cardNumber = trick.cards.firstIndex(where: {$0 == card})! + 1
                        card.data = (trickNumber * 4) + cardNumber
                        trick.cards[cardNumber - 1].data = card.data
                    } else {
                        card.data = 52
                    }
                }
            }
        }
    }
    
    // MARK: - Double Dummy
    
    var divergedCardsPlayed: Int {
        // Calculate number of cards played when DD diverges from actual play
        get {
            if ddDiverged?.reason ?? .nonOptimalPlay == .wrongContract {
                0
            } else if let trick = ddDiverged?.trick, let cards = ddDiverged?.card {
                getCardsPlayed(trickNumber: trick, cardsPlayed: cards)
            } else {
                maxCards
            }
        }
    }
    
    var playScore : DoubleDummyPlayScores? {
        // Get Play Scores class for current trick number and cards played
        let trickNumber = max(0, trickNumber - (cardsPlayed == 4 ? 0 : 1))
        let cardNumber = (cardsPlayed == 4 ? 0 : cardsPlayed)
        if ddState == .ready && tricks.count != 0 && (trickNumber < tricks.count || (trickNumber == tricks.count && cardsPlayed <= 3)) {
            return tricks[trickNumber].playScores[cardNumber]
        } else {
            return nil
        }
    }
    
    func replaceCard(board: BoardViewModel, selectedTraveller: Binding<TravellerViewModel>, card: Card, seat: Seat) {
        // Replace the current card with the card provided and recalculate double dummy play from this point forward
        let trickNumber = max(0, trickNumber - (cardsPlayed == 4 ? 0 : 1))
        let cardNumber = (cardsPlayed == 4 ? 0 : cardsPlayed)
        if ddState == .ready && (trickNumber < tricks.count || (trickNumber == tricks.count && cardsPlayed <= 3)),
           let playScores = tricks[trickNumber].playScores[cardNumber] {
            
            // Need to swap the new card with the card already in that position to keep the deal intact
            if let existingTrickNumber = tricks.firstIndex(where: {$0.cards.contains(card)}),
               let existingCardNumber = tricks[existingTrickNumber].cards.firstIndex(where: {$0 == card}) {
                
                let existingCard = tricks[trickNumber].cards[cardNumber]
                tricks[trickNumber].cards[cardNumber] = card
                tricks[existingTrickNumber].cards[existingCardNumber] = existingCard
                
                let ddAdjustment = ((playScores.tricksByCard[card] ?? 0) - (playScores.tricksByCard[existingCard] ?? 0)) * ( seat.pair == declarer.pair ? 1 : -1 )
                ddManualAdjustments += ddAdjustment
                
                if getCardsPlayed(trickNumber: trickNumber + 1, cardsPlayed: cardNumber) <= divergedCardsPlayed {
                    // Change a card before the divergence point - update diverged reason
                    ddDiverged = DDDiverged(reason: .manualOverride, trick: trickNumber + 1, card: cardNumber)
                }
                
                Task {
                    do {
                        try await buildTricksFromDoubleDummy(board: board, selectedTraveller: selectedTraveller, sitting: sitting, after: getCardsPlayed(trickNumber: trickNumber + 1, cardsPlayed: cardNumber) + 1)
                        PlayerBarMovements.forwardCard.move(state: self)
                    } catch {
                        // TODO Should handle this
                        fatalError()
                    }
                }
            }
        }
    }
    
    // MARK: - Main DD Build
    
    func buildTricksFromDoubleDummy(board: BoardViewModel, selectedTraveller: Binding<TravellerViewModel>, myTraveller: TravellerViewModel? = nil, sitting: Seat, after skipCardsPlayed: Int = -1) async throws {
        // Main engine to build the cards played from actual play and (after divergence) double dummy
        
        await Task.yield() // Allow main thread to catch up

        if skipCardsPlayed < 0 {
            ddDiverged = nil
        }
        
        if let myTraveller, selectedTraveller.wrappedValue.playData != "" && tricks.count > 0 && skipCardsPlayed < 0 {
            selectedTraveller.wrappedValue = chooseMatchingTraveller(board: board, selectedTraveller: selectedTraveller.wrappedValue, myTraveller: myTraveller)
        }
        
        let lead = Card(string: selectedTraveller.wrappedValue.lead)
        
        if skipCardsPlayed < 0 {
            // Not skipping - initialise everything
            if ddDiverged == nil {
                contract = selectedTraveller.wrappedValue.contract
            }
            
            // Rebuild play data for this traveller - even if it was for a different contract
            constructTricks(playData: selectedTraveller.wrappedValue.playData, declarer: declarer, trumps: contract.suit)
            
            // Reset tricks etc
            trickNumber = 0
            cardsPlayed = 0
            ddManualAdjustments = 0
            ddSelected = nil
        }
 
        // Check against double dummy and overwrite once divergent
        let deal = Deal(cards: board.hand, playData: selectedTraveller.wrappedValue.playData)
        var onLead = declarer.leftOpponent
        var lastTrick: Trick? = nil
        
        for trickNumber in 0...12 {
            // Get next trick or create (and append) a new one if there isn't one
            var trick: Trick
            if trickNumber < tricks.count {
                trick = tricks[trickNumber]
            } else {
                let nsTricks = lastTrick?.nsTricks ?? 0
                trick = Trick(trick: trickNumber, lead: onLead, cards: [], winner: .unknown, nsTricks: nsTricks)
                tricks.append(trick)
            }
            trick.onLead = onLead
            
            // Now scan cards in trick
            for cardNumber in 0...3 {
                try Task.checkCancellation()
                
                let cardsPlayed = getCardsPlayed(trickNumber: trickNumber + 1, cardsPlayed: cardNumber)
                if cardsPlayed >= skipCardsPlayed {
                    // Don't change any tricks / cards until we get to the skip point
                    
                    // Check projected scores for each card left in deal
                    let playScores: DoubleDummyPlayScores = try await ddAnalysis.evaluatePosition(remainingDeal: deal, contract: contract, trickLeader: onLead, cardsOnTable: Array(trick.cards.prefix(cardNumber)), optimalOnly: false)
                    trick.playScores[cardNumber] = playScores
                    
                    // Calculate next card - start with any optimal card
                    var card = playScores.anyOptimal(preferHigh: sitting.pair == onLead.offset(by: cardNumber).pair)!
                    if ddDiverged == nil && cardNumber < trick.cards.count || cardsPlayed == 0 {
                        // Still convergent and have a next card - check if it is optimal
                        var nextCard: Card
                        if cardsPlayed == 0 && lead.suit != .blank {
                            nextCard = lead
                        } else {
                            nextCard = trick.cards[cardNumber]
                        }
                        if playScores.isOptimal(nextCard) {
                            card = nextCard
                        } else {
                            // Diverged at this point
                            ddDiverged = DDDiverged(trick: trickNumber + 1, card: cardNumber, actualPlayed: nextCard, doubleDummyPlayed: card)
                        }
                    }
                    
                    // Set the card played number on the card - to avoid it being referenced before it is ready
                    card.data = (trickNumber * 4) + cardNumber
                    
                    // Add / replace card in the current trick
                    if cardNumber == trick.cards.count {
                        trick.cards.append(card)
                    } else {
                        trick.cards[cardNumber] = card
                    }
                    
                }
                
                // If the current trick is now complete then fill in the winner, update the on lead player and update nsTricks
                if cardNumber == 3 {
                    trick.updateWinner(trumps: contract.suit, onLead: onLead)
                    trick.nsTricks = (lastTrick?.nsTricks ?? 0) + (trick.winner.pair == .ns ? 1 : 0)
                    onLead = trick.winner
                    
                    // Finally update last trick
                    lastTrick = trick
                }
                
                // Remove card from the deal
                deal.remove(card: trick.cards[cardNumber])
            }
        }
        setTricks()
        ddState = .ready
    }
    
    func chooseMatchingTraveller(board: BoardViewModel, selectedTraveller: TravellerViewModel, myTraveller: TravellerViewModel) -> TravellerViewModel {
        // Helper routine to find the best traveller to use for the current contract and declarer
        var traveller = selectedTraveller
        if contract.suit != selectedTraveller.contract.suit || declarer != selectedTraveller.declarer {
            // Selected traveller doesn't match contract & declarer - Check if my traveller matches
            if contract.suit == myTraveller.contract.suit && declarer == myTraveller.declarer {
                // Matches my traveller - use it
                traveller = myTraveller
            } else if let contractTraveller = Scorecard.current.travellers(board: board.boardIndex, session: board.session).first(where: {$0.contract.suit == contract.suit && $0.declarer == declarer}) {
                traveller = contractTraveller
            } else {
                // Can't find play data that matches suit and declarer
                ddDiverged = DDDiverged(reason: .wrongContract)
            }
        }
        return traveller
    }
}
