//
//  DD Analysis View.swift
//  BridgeScore
//
//  Created by Marc Shearer on 14/12/2026.
//

import SwiftUI

public enum DDState {
    case inactive
    case needsRecalculate
    case calculating
    case ready
    case editing
}

@Observable class DDDiverged {
    let wrongContract: Bool
    let trick: Int
    let card: Int
    let actualPlayed: Card
    let doubleDummyPlayed: Card
    
    init(wrongContract: Bool = false, trick: Int = -1, card: Int = -1, actualPlayed: Card = Card(), doubleDummyPlayed: Card = Card()) {
        self.wrongContract = wrongContract
        self.trick = trick
        self.card = card
        self.actualPlayed = actualPlayed
        self.doubleDummyPlayed = doubleDummyPlayed
    }
}

struct DDAnalysisView : View {
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var myTraveller: TravellerViewModel
    @Binding var selectedTraveller: TravellerViewModel
    var completion: ()->()
    
    @State var sitting: Seat = .unknown
    @State var analysis = DealAnalysis()
    @FocusState private var isAnalysisFocused: Bool
    @State var initialised: Bool = false
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: bannerHeight + bannerBottom)
            VStack(spacing: 0) {
                if state.ddState == .ready || state.ddState == .editing {
                    DDAnalysisParametersView(state: state, board: $board, selectedTraveller: $selectedTraveller, updateTraveller: chooseMatchingTraveller)
                }
                if state.ddState == .ready {
                    Spacer().frame(height: 20)
                    DDAnalysisExpectedView(state: state)
                    Spacer().frame(height: 20)
                    if state.diverged == nil || !state.diverged!.wrongContract {
                        DDAnalysisDivergedView(state: state)
                    }
                    Spacer().frame(height: 40)
                    DDAnalysisHandView(state: state, board: $board, traveller: $selectedTraveller)
                    Spacer().frame(height: 30)
                    DDAnalysisPlayerView(state: state, board: $board, traveller: $selectedTraveller)
                } else if state.ddState == .calculating {
                    Spacer()
                    Text("Calculating...")
                        .font(defaultFont)
                }
                Spacer().frame(height: 50)
                if state.ddState != .editing {
                    Centered {
                        FloatingRoundedButton(text: "Close") {
                            completion()
                        }
                    }
                }
                Spacer()
            }
        }
        .background {
            if state.ddState != .editing {
                KeyInterceptor(ignoreKeys: Binding.constant(false)) { key in
                    switch key.keyCode {
                    case .keyboardEscape:
                        completion()
                    default:
                        break
                    }
                }
            }
        }
        .task(id: state.recalculateDD) {
            if !initialised {
                // Only run this on startup
                state.doubleDummy = true
                state.contract.copy(from: selectedTraveller.contract)
                state.declarer = selectedTraveller.declarer
            }
            
            if state.ddState == .needsRecalculate || !initialised {
                initialised = true
                state.ddState = .calculating
                sitting = state.declarer.seatPlayer(.lhOpponent)
                state.ddSelected = nil
                if let vulnerability = board.vulnerability.ddsVulnerability {
                    await analysis.analyseDeal(pbn: state.deal.pbn, vulnerability: vulnerability)
                    state.tricksMade = analysis.table[state.contract.suit]?[state.declarer] ?? 0
                }
                do {
                    try await buildTricksFromDoubleDummy()
                } catch {
                    // TODO: - should probably tidy up at this point
                }
                state.ddState = .ready
            }
        }
    }
        
    func buildTricksFromDoubleDummy() async throws {
        await Task.yield() // Allow main thread to catch up
        
        state.diverged = nil
        
        if selectedTraveller.playData != "" && state.tricks.count > 0 {
            // Rebuild tricks from play data and then DD after divergence
            selectedTraveller = chooseMatchingTraveller(selectedTraveller: selectedTraveller)
        }
        if state.diverged == nil {
            state.contract = selectedTraveller.contract
        }
        
        // Rebuild play data for this traveller - even if it was for a different contract
        state.constructTricks(playData: selectedTraveller.playData, declarer: state.declarer, trumps: state.contract.suit)
        
        // Check against double dummy and overwrite once divergent
        state.trickNumber = 0
        state.cardsPlayed = 0
        let deal = Deal(cards: board.hand, playData: selectedTraveller.playData)
        var onLead = state.declarer.leftOpponent
        var lastTrick: Trick? = nil
        
        for trickNumber in 0...12 {
            // Get next trick or create (and append) a new one if there isn't one
            var trick: Trick
            if trickNumber < state.tricks.count {
                trick = state.tricks[trickNumber]
            } else {
                let nsTricks = lastTrick?.nsTricks ?? 0
                trick = Trick(trick: trickNumber, lead: onLead, cards: [], winner: .unknown, nsTricks: nsTricks)
                state.tricks.append(trick)
            }
            trick.onLead = onLead
            
            // Now scan cards in trick
            for cardNumber in 0...3 {
                try Task.checkCancellation()
                
                // Check projected scores for each card left in deal
                let playScores: DoubleDummyPlayScores = try await analysis.evaluatePosition(remainingDeal: deal, contract: state.contract, trickLeader: onLead, cardsOnTable: Array(trick.cards.prefix(cardNumber)), optimalOnly: false)
                trick.playScores[cardNumber] = playScores
                
                // Calculate next card - start with any optimal card
                var card = playScores.anyOptimal!
                if state.diverged == nil && cardNumber < trick.cards.count {
                    // Still convergent and have a next card - check if it is optimal
                    let nextCard = trick.cards[cardNumber]
                    if playScores.isOptimal(nextCard) {
                        card = nextCard
                    } else {
                        // Diverged at this point
                        state.diverged = DDDiverged(trick: trickNumber + 1, card: cardNumber, actualPlayed: nextCard, doubleDummyPlayed: card)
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
                
                // Remove card from the deal
                deal.remove(card: card)
                
                // If the current trick is now complete then fill in the winner, update the on lead player and update nsTricks
                if cardNumber == 3 {
                    trick.updateWinner(trumps: state.contract.suit, onLead: onLead)
                    trick.nsTricks = (lastTrick?.nsTricks ?? 0) + (trick.winner.pair == .ns ? 1 : 0)
                    onLead = trick.winner

                    // Finally update last trick
                    lastTrick = trick

                }
            }
        }
        state.setTrick()
        state.ddState = .ready
    }
    
    func chooseMatchingTraveller(selectedTraveller: TravellerViewModel) -> TravellerViewModel {
        var traveller = selectedTraveller
        if state.contract.suit != selectedTraveller.contract.suit || state.declarer != selectedTraveller.declarer {
            // Selected traveller doesn't match contract & declarer - Check if my traveller matches
            if state.contract.suit == myTraveller.contract.suit && state.declarer == myTraveller.declarer {
                // Matches my traveller - use it
                traveller = myTraveller
            } else if let contractTraveller = Scorecard.current.travellers(board: board.boardIndex, session: board.session).first(where: {$0.contract.suit == state.contract.suit && $0.declarer == state.declarer}) {
                traveller = contractTraveller
            } else {
                // Can't find play data that matches suit and declarer
                state.diverged = DDDiverged(wrongContract: true)
            }
        }
        return traveller
    }
}

struct DDAnalysisParametersView : View {
    let state: HandState
    var font: Font = .title2
    @Binding var board: BoardViewModel
    @Binding var selectedTraveller: TravellerViewModel
    var updateTraveller: ((TravellerViewModel)->(TravellerViewModel))
    
    @State var suit: Suit = .blank
    @State var declarer: Seat = .unknown
    
    var body: some View {
        VStack(spacing: 0) {
            DDAnalysisWrapperView {
                HStack {
                    Spacer().frame(width: 50)
                    if state.ddState == .editing {
                        VStack {
                            HStack {
                                LeadingText("Suit:")
                                    .frame(width: 100)
                                    .font(.title2)
                                SegmentedPicker(options: Suit.validCases, selection: $suit, label: { option, isSelected in
                                    Text(option.colorString)
                                        .font(.title)
                                })
                                .frame(height: 30)
                            }
                            Spacer().frame(height: 50)
                            HStack {
                                LeadingText("Declarer:")
                                    .frame(width: 100)
                                    .font(.title2)
                                SegmentedPicker(options: Seat.validCases, selection: $declarer, label: { option, isSelected in
                                    Text(option.string)
                                        .font(.title)
                                })
                                .frame(height: 30)
                            }
                        }
                        .frame(height: 200)
                    } else {
                        HStack {
                            Spacer()
                            Text("Analysing: " + state.contract.suit.colorString + " contracts by " + state.declarer.string)
                            Spacer().frame(width: 40)
                            CustomButton(text: "Change", color: .highlightButton) {
                                state.ddState = .editing
                            }
                            Spacer()
                        }
                        .frame(height: 60)
                        .font(font)
                    }
                    Spacer().frame(width: 50)
                }
            }
            if state.ddState == .editing {
                Spacer().frame(height: 10)
                Centered {
                    FloatingRoundedButton(text: changed ? "Update" : "Close", action: recalculate)
                }
                Spacer()
            }
        }
        .onAppear {
            suit = state.contract.suit
            declarer = state.declarer
        }
    }
    
    var changed: Bool { suit != state.contract.suit || declarer != state.declarer }
    
    func recalculate() {
        
        if changed , let level = ContractLevel(rawValue: max(1, (board.doubleDummy[declarer]?[suit]?.tricks ?? 7) - Values.trickOffset)) {
            state.contract = Contract(level: level, suit: suit)
            state.declarer = declarer
            state.ddState = .needsRecalculate
            selectedTraveller = updateTraveller(selectedTraveller)
            if state.contract != selectedTraveller.contract {
                state.contract = selectedTraveller.contract
            }
        } else {
            state.ddState = .ready
        }
    }
}

struct DDAnalysisExpectedView : View {
    let state: HandState
    var font: Font = .title2
    
    var body: some View {
        DDAnalysisWrapperView {
            HStack {
                Spacer()
                if declarerMakesChange != 0 {
                    Text("Playing the \(state.ddSelected!.colorString) would change the Double Dummy prediction to North making \(state.tricksMade + declarerMakesChange) tricks")
                } else {
                    Text("Double Dummy predicts \(state.declarer.string) making \(state.tricksMade) trick\(state.tricksMade == 1 ? "" : "s")")
                }
                Spacer()
            }
            .multilineTextAlignment(.center)
            .frame(height: 60)
            .font(font)
        }
    }
    
    var declarerMakesChange : Int {
        if let playScore = state.playScore, let bestTricks = playScore.bestTricks, let selected = state.ddSelected, let makes = playScore.tricksByCard[selected] {
            if state.toPlay.pair == state.declarer.pair {
                return makes - bestTricks
            } else {
                return bestTricks - makes
            }
        } else {
            return 0
        }
    }
    
}

struct DDAnalysisDivergedView : View {
    let state: HandState
    var font: Font = .title2
    
    var body: some View {
        DDAnalysisWrapperView {
            VStack(spacing: 0) {
                if let diverged = state.diverged {
                    let divergedHere = state.totalCardsPlayed == (state.divergedCardsPlayed)
                    HStack {
                        Spacer()
                        let actualCard = divergedHere ? AttributedString(diverged.actualPlayed.string) : diverged.actualPlayed.colorString
                        Text("Actual play diverged from Double Dummy on \(divergedHere ? "this trick" : "trick \(diverged.trick)") when \(state.tricks[diverged.trick].onLead.offset(by: diverged.card).string) \(diverged.card == 0 ? "led" : "played") the " + actualCard + " instead of an optimal card")
                        Spacer()
                    }
                    .palette(divergedHere ? .highlightTile : .clear)
                } else {
                    MiddleCenteredText(text: "Actual play did not diverge from Double Dummy")
                }
            }.multilineTextAlignment(.center)
            .frame(height: 60)
            .font(font)
        }
    }
}

struct DDAnalysisHandView : View {
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var traveller: TravellerViewModel
    @State var rotated: Int = 0
    
    var body: some View {
        HStack {
            Spacer().frame(minWidth: 10, maxWidth: 100)
            DDAnalysisWrapperView {
                HStack(spacing: 0) {
                    @Bindable var bindableState = state
                    HandViewHand(state: state, board: $board, traveller: $traveller, sitting: $bindableState.toPlay, player: .player, rotated: $rotated, background: Palette.handTable, inDoubleDummy: true)
                }
            }
            .frame(width: 400, height: 250)
            Spacer().frame(width: 20)
            VStack(spacing: 0) {
                let text = state.ddSelected == nil || state.ddSelected == state.nextCard ? "" : "Play " + state.ddSelected!.colorString
                FloatingRoundedButton(attributedText: text) {
                    state.replaceCard(card: state.ddSelected)
                }
                .disabled(text == "")
                Spacer()
            }
            Spacer()
        }
        .frame(width: 500, height: 250)
    }
}


struct DDAnalysisPlayerView : View {
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var traveller: TravellerViewModel
    
    var body: some View {
        DDAnalysisWrapperView {
            HandViewPlayerBar(state: state, board: $board, traveller: $traveller, inDoubleDummy: true)
        }
        .frame(height: 50)
    }
}

struct DDAnalysisWrapperView<Content> : View where Content : View {
    var content: ()->(Content)
    var margin: CGFloat = 20
    var font: Font = .title2
    
    var body: some View {
        HStack() {
            Spacer().frame(width: margin)
            HStack(alignment: .center) {
                content()
            }
            .palette(.handTable)
            .cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 7)
                .stroke(Palette.separator.background,  lineWidth: 2))
            Spacer().frame(width: margin)
        }
    }
}
