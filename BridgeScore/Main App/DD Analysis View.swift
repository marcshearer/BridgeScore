//
//  DD Analysis View.swift
//  BridgeScore
//
//  Created by Marc Shearer on 14/12/2026.
//

import SwiftUI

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
    @Binding var traveller: TravellerViewModel
    var completion: ()->()
    
    @State var sitting: Seat = .unknown
    @State var analysis = DealAnalysis()
    @FocusState private var isAnalysisFocused: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: bannerHeight + bannerBottom)
            VStack(spacing: 0) {
                DDAnalysisContractView(state: state)
                Spacer().frame(height: 20)
                DDAnalysisExpectedView(state: state)
                Spacer().frame(height: 20)
                if let diverged = state.diverged, !diverged.wrongContract {
                    DDAnalysisDivergedView(state: state, diverged: diverged)
                }
                Spacer().frame(height: 40)
                DDAnalysisHandView(state: state, board: $board, traveller: $traveller)
                Spacer().frame(height: 30)
                DDAnalysisPlayerView(state: state, board: $board, traveller: $traveller)
                Spacer()
                HStack(spacing: 0) {
                    Spacer()
                    BiddingEditorButton(text: "Cancel") {
                        completion()
                    }
                    Spacer()
                }
                Spacer().frame(height: 60)
            }
        }
        .background {
            KeyInterceptor(ignoreKeys: Binding.constant(false)) { key in
                switch key.keyCode {
                case .keyboardEscape:
                    completion()
                default:
                    break
                }
            }
        }
        .task {
            state.doubleDummy = true
            state.contract.copy(from: traveller.contract)
            state.declarer = traveller.declarer
            sitting = state.declarer.seatPlayer(.lhOpponent)
            if let vulnerability = board.vulnerability.ddsVulnerability {
                await analysis.analyseDeal(pbn: state.deal.pbn, vulnerability: vulnerability)
                state.tricksMade = analysis.table[state.contract.suit]?[state.declarer] ?? 0
            }
            do {
                try await buildTricksFromDoubleDummy()
            } catch {
                // TODO: - should probably tidy up at this point
            }
        }
    }
        
    func buildTricksFromDoubleDummy() async throws {
        state.diverged = nil
        state.ddReady = false
        
        if traveller.playData != "" && state.tricks.count > 0 {
            // Rebuild tricks from play data and then DD after divergence
            if state.contract.suit != traveller.contract.suit || state.declarer != traveller.declarer {
                // Try to find another traveller which matches suit and declarer
                if let contractTraveller = Scorecard.current.travellers(board: board.boardIndex, session: board.session).first(where: {$0.contract.suit == state.contract.suit && $0.declarer == state.declarer}) {
                    traveller = contractTraveller
                } else {
                    // Can't find play data that matches suit and declarer
                    state.diverged = DDDiverged(wrongContract: true)
                }
            }
            // Rebuild play data for this traveller
            state.constructTricks(playData: traveller.playData, declarer: state.declarer, trumps: state.contract.suit)
        }
        // Check against double dummy and overwrite once divergent
        state.trickNumber = 0
        state.cardsPlayed = 0
        let deal = Deal(cards: board.hand, playData: traveller.playData)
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
                let playScores: DoubleDummyPlayScores = try await analysis.evaluatePosition(remainingDeal: deal, contract: state.contract, trickLeader: onLead, cardsOnTable: Array(trick.cards.prefix(cardNumber)))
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
                        state.diverged = DDDiverged(trick: trickNumber, card: cardNumber, actualPlayed: nextCard, doubleDummyPlayed: card)
                    }
                }
                
                // Set the trick number on the card - to avoid it being referenced before it is ready
                card.data = trickNumber
                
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
        state.ddReady = true
    }
}

struct DDAnalysisContractView : View {
    let state: HandState
    var font: Font = .title2
    
    var body: some View {
        DDAnalysisWrapperView {
            HStack {
                Spacer()
                Text("Contract:   " + state.contract.colorString + " by " + state.declarer.string)
                Spacer().frame(width: 40)
                CustomButton(text: "Change", color: .highlightButton) {
                    
                }
                Spacer()
            }
            .frame(height: 60)
            .font(font)
        }
    }
}

struct DDAnalysisExpectedView : View {
    let state: HandState
    var font: Font = .title2
    
    var body: some View {
        DDAnalysisWrapperView {
            HStack {
                Spacer().frame(width: 50)
                Text("Double Dummy predicts \(state.declarer.string) making \(state.tricksMade) trick\(state.tricksMade == 1 ? "" : "s")")
                Spacer()
            }
            .frame(height: 60)
            .font(font)
        }
    }
}

struct DDAnalysisDivergedView : View {
    let state: HandState
    let diverged: DDDiverged
    var font: Font = .title2
    
    var body: some View {
        DDAnalysisWrapperView {
            CenteredAttributedText("Play diverged from Double Dummy on trick \(diverged.trick + 1) when \(state.tricks[diverged.trick].onLead.offset(by: diverged.card).string) \(diverged.card == 0 ? "led" : "played") the " + diverged.actualPlayed.colorString + " instead of the " + diverged.doubleDummyPlayed.colorString)
                .multilineTextAlignment(.center)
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
        DDAnalysisWrapperView {
            HStack(spacing: 0) {
                @Bindable var bindableState = state
                HandViewHand(state: state, board: $board, traveller: $traveller, sitting: $bindableState.toPlay, player: .player, rotated: $rotated, background: Palette.handTable, inDoubleDummy: true)
            }
        }.debugPrint("To play: \(state.trickNumber) \(state.toPlay.string) \(state.onLead.string) \(state.cardsPlayed)")
        .frame(width: 400, height: 250)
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
