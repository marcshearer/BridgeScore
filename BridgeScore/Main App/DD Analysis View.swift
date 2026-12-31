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

public enum DDDivergeReason {
    case wrongContract
    case manualOverride
    case nonOptimalPlay
}

@Observable class DDDiverged {
    let reason: DDDivergeReason
    let trick: Int
    let card: Int
    let actualPlayed: Card
    let doubleDummyPlayed: Card
    
    init(reason: DDDivergeReason = .nonOptimalPlay, trick: Int = -1, card: Int = -1, actualPlayed: Card = Card(), doubleDummyPlayed: Card = Card()) {
        self.reason = reason
        self.trick = trick
        self.card = card
        self.actualPlayed = actualPlayed
        self.doubleDummyPlayed = doubleDummyPlayed
    }
}

struct DDAnalysisView : View {
    @Binding var overlayAnalysis: OverlayAnalysis?
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var myTraveller: TravellerViewModel
    @Binding var selectedTraveller: TravellerViewModel
    @Binding var sitting: Seat
    var completion: ()->()
    
    @FocusState private var isAnalysisFocused: Bool
    @State var initialised: Bool = false
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 10)
            VStack(spacing: 0) {
                if state.ddState == .ready || state.ddState == .editing {
                    DDAnalysisParametersView(state: state, board: $board, selectedTraveller: $selectedTraveller, myTraveller: $myTraveller, updateTraveller: state.chooseMatchingTraveller)
                }
                if state.ddState == .ready {
                    Spacer().frame(height: 20)
                    DDAnalysisExpectedView(state: state)
                    if (state.ddDiverged == nil || state.ddDiverged!.reason != .wrongContract) && (state.havePlay || state.ddDiverged != nil) {
                        // Don't show if wrong contract, no tricks (unless lead was wrong)
                        Spacer().frame(height: 20)
                        DDAnalysisDivergedView(state: state)
                    }
                    Spacer().frame(height: 40)
                    DDAnalysisHandView(state: state, board: $board, traveller: $selectedTraveller)
                    Spacer().frame(height: 30)
                    DDAnalysisPlayerView(state: state, board: $board, traveller: $selectedTraveller)
                } else if state.ddState == .calculating {
                    Spacer()
                    FloatingRoundedButton(text: "Calculating...", width: 250, height: 70) { }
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
        .onChange(of: selectedTraveller) {
            initialised = false
            state.ddRecalculate += 1
        }
        .background {
            if overlayAnalysis == .doubleDummy && state.ddState != .editing {
                KeyInterceptor(ignoreKeys: Binding.constant(false)) { key in
                    switch key.keyCode {
                    case .keyboardEscape:
                        completion()
                    default:
                        break
                    }
                }
                .id(overlayAnalysis)
            }
        }
        .task(id: state.ddRecalculate) {
            if !initialised {
                // Only run this on startup
                state.inDoubleDummy = true
                state.contract.copy(from: selectedTraveller.contract)
                state.declarer = selectedTraveller.declarer
            }
            
            if state.ddState == .needsRecalculate || !initialised {
                initialised = true
                state.ddState = .calculating
                state.ddSelected = nil
                state.ddDiverged = nil
                if let vulnerability = board.vulnerability.ddsVulnerability {
                    await state.ddDealAnalysis.analyseDeal(pbn: state.deal.pbn, vulnerability: vulnerability)
                    state.tricksMade = state.ddDealAnalysis.table[state.contract.suit]?[state.declarer] ?? 0
                }
                do {
                    try await state.buildTricksFromDoubleDummy(board: board, selectedTraveller: $selectedTraveller, myTraveller: myTraveller, sitting: sitting)
                } catch {
                    // TODO: - should probably handle this
                }
                state.ddState = .ready
            }
        }
    }
}

struct DDAnalysisParametersView : View {
    let state: HandState
    var font: Font = .title2
    @Binding var board: BoardViewModel
    @Binding var selectedTraveller: TravellerViewModel
    @Binding var myTraveller: TravellerViewModel
    var updateTraveller: ((BoardViewModel, TravellerViewModel, TravellerViewModel)->(TravellerViewModel))
    
    @State var suit: Suit = .blank
    @State var declarer: Seat = .unknown
    
    var body: some View {
        VStack(spacing: 0) {
            DDAnalysisWrapperView {
                HStack {

                    if state.ddState == .editing {
                        HStack {
                            Spacer().frame(width: 20)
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
                            Spacer().frame(minWidth: 20, maxWidth: 50)
                        }
                        .frame(height: 200)
                    } else {
                        HStack {
                            Spacer(minLength: 0)
                            Text("Analysing: " + state.contract.suit.colorString + " contracts by " + state.declarer.string)
                            Spacer().frame(width: 20)
                            CustomButton(text: "Change", color: .highlightButton) {
                                state.ddState = .editing
                            }
                            Spacer().frame(width: 30)
                        }
                        .frame(height: 60)
                        .font(font)
                    }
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
            selectedTraveller = updateTraveller(board, selectedTraveller, myTraveller)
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
                } else if state.ddManualAdjustments != 0 {
                    Text("Double Dummy predicts \(state.declarer.string) making \(state.tricksMade + state.ddManualAdjustments) trick\(state.tricksMade == 1 ? "" : "s") (originally \(state.tricksMade)) due to manual changes")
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
                if let diverged = state.ddDiverged {
                    let divergedHere = state.totalCardsPlayed == (state.divergedCardsPlayed)
                    HStack {
                        let onLead = state.tricks[diverged.trick - 1].onLead.offset(by: diverged.card).string
                        let divergedTrick = divergedHere ? "at this point" : "on trick \(diverged.trick)"
                        let played = diverged.card == 0 ? "led" : "played"
                        let actualCard = divergedHere ? AttributedString(diverged.actualPlayed.string) : diverged.actualPlayed.colorString
                        Spacer()
                        if diverged.reason == .manualOverride {
                            Text("Double dummy play sequence was manually modified for \(onLead) \(divergedTrick)")
                        } else {
                            Text("Actual play diverged from Double Dummy \(divergedTrick) when \(onLead) \(played) the " + actualCard + " instead of an optimal card")
                        }
                        if !divergedHere {
                            Spacer().frame(width: 40)
                            CustomButton(text: "Show", color: .highlightButton) {
                                PlayerBarMovements.specificCard(trick: diverged.trick, card: diverged.card).move(state: state)
                            }
                            Spacer().frame(width: 40)
                        }
                        Spacer()
                    }
                    .frame(height: 85)
                    .palette(divergedHere ? .highlightTile : .clear)
                } else {
                    MiddleCenteredText(text: "Actual play did not diverge from Double Dummy")
                        .frame(height: 85)
                }
            }.multilineTextAlignment(.center)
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
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    let text = state.ddSelected == nil || state.ddSelected == state.nextCard ? "" : "Play " + state.ddSelected!.colorString
                    FloatingRoundedButton(attributedText: text) {
                        state.replaceCard(board: board, selectedTraveller: $traveller, card: state.ddSelected!, seat: state.toPlay.offset(by: rotated))
                    }
                    .disabled(text == "")
                    Spacer().frame(width: 10)
                }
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
    @State private var overlayAnalysis: OverlayAnalysis? = nil
    
    var body: some View {
        DDAnalysisWrapperView {
            HandViewPlayerBar(state: state, board: $board, traveller: $traveller, overlayAnalysis: $overlayAnalysis, inDoubleDummy: true)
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
