//
//  Hand Viewer.swift
//  BridgeScore
//
//  Created by Marc Shearer on 28/08/2023.
//

import SwiftUI
import UIKit

@MainActor @Observable class HandState {
    var trickNumber = 0
    var deal = Deal()
    var tricks: [Trick] = []
    var visible = Array(repeating: false, count: 4)
    var cardsPlayed = 0
    var animateTrick: Bool = false
    var showClaim = false
    var bidAnnounce = ""
    var contract = Contract()
    var declarer = Seat.unknown
    var tricksMade: Int = 0
    var diverged: DDDiverged? = nil
    
    // Double dummy
    var doubleDummy = false
    var recalculateDD : Int = 0
    var ddChangeId = UUID()             // Used to trigger an update to the DD grid view
    var ddState: DDState = .inactive {
            didSet { if ddState == .needsRecalculate && oldValue != .needsRecalculate { recalculateDD += 1 }}
        }
    var ddSelected: Card? = nil
        
    func getCardsPlayed(trickNumber: Int, cardsPlayed: Int) -> Int {
        (max(0, min(tricks.count, trickNumber) - 1) * 4) + max(0, min(4, cardsPlayed, (tricks.last?.cards.count ?? 0)))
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
    
    var divergedCardsPlayed: Int {
        get {
            if diverged?.wrongContract ?? false {
                0
            } else if let trick = diverged?.trick, let cards = diverged?.card {
                getCardsPlayed(trickNumber: trick, cardsPlayed: cards)
            } else {
                maxCards
            }
        }
    }
    
    var maxCards: Int { tricks.map({ $0.cards.count }).reduce(0,+)}
    
    func update(from traveller: TravellerViewModel) {
        doubleDummy = false
        contract = traveller.contract
        declarer = traveller.declarer
        tricksMade = traveller.tricksMade
        trickNumber = 0
        diverged = nil
        constructTricks(playData: traveller.playData, declarer: declarer, trumps: contract.suit)
    }
    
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
    
    var playScore : DoubleDummyPlayScores? {
        let trickNumber = max(0, trickNumber - (cardsPlayed == 4 ? 0 : 1))
        let cardNumber = (cardsPlayed == 4 ? 0 : cardsPlayed)
        if ddState == .ready && (trickNumber < tricks.count || (trickNumber == tricks.count && cardsPlayed <= 3)) {
            return tricks[trickNumber].playScores[cardNumber]
        } else {
            return nil
        }
    }
    
    var nextCard: Card? {
        let trickNumber = max(0, trickNumber - (cardsPlayed == 4 ? 0 : 1))
        let cardNumber = (cardsPlayed == 4 ? 0 : cardsPlayed)
        if ddState == .ready && (trickNumber < tricks.count || (trickNumber == tricks.count && cardsPlayed <= 3)) {
            return tricks[trickNumber].cards[cardNumber]
        } else {
            return nil
        }
    }
    
    func replaceCard(card: Card) {
        let trickNumber = max(0, trickNumber - (cardsPlayed == 4 ? 0 : 1))
        let cardNumber = (cardsPlayed == 4 ? 0 : cardsPlayed)
        if ddState == .ready && (trickNumber < tricks.count || (trickNumber == tricks.count && cardsPlayed <= 3)) {
            tricks[trickNumber].cards[cardNumber] = card
            
        }
    }
    func constructTricks(playData: String, declarer: Seat, trumps: Suit) {
        let data = playData.removingPercentEncoding!.components(separatedBy: "|")
        tricks = []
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
        setTrick()
    }
    
    func setTrick() {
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
}

struct HandViewerForm: View {
    let state = HandState()
    @State var board: BoardViewModel
    @State var traveller: TravellerViewModel
    @State var sitting: Seat
    @State var stopEdit = false
    @State var rotated = 0
    @State var editBidding = false
    @State var canEditBidding = false
    @State var analyseDD = false
    @State var allowDDAnalysis = true
    @StateObject var bids = Auction()
    
    var body: some View {
        
        StandardView("HandViewerForm") {
            VStack {
                HandViewer(state: state, board: $board, traveller: $traveller, bids: bids, sitting: $sitting, rotated: $rotated, stopEdit: $stopEdit, editBidding: $editBidding, canEditBidding: $canEditBidding, analyseDD: $analyseDD, allowDDAnalysis: $allowDDAnalysis)
                Spacer().frame(height: 2)
                HandViewButtonBar()
                Spacer().frame(height: 2)
            }
            .background(Palette.handTable.background)
        }
    }
}
    
struct HandViewButtonBar: View {
    @Environment(\.presentationMode) var presentationMode: Binding<PresentationMode>
    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                HandViewButton(label: "Close", highlight: true) {
                    presentationMode.wrappedValue.dismiss()
                }
                Spacer()
            }
            Spacer()
        }.frame(height: 80)
    }
    
    private func HandViewButton(label: String, highlight: Bool = false, disabled: (()->(Bool))? = { false }, action: @escaping ()->()) -> some View {
        
        VStack {
            let enabled = !(disabled?() ?? false)
            Button {
                action()
            } label: {
                let color = highlight ? Palette.highlightButton : (enabled ? Palette.enabledButton : Palette.disabledButton)
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Text(label)
                        Spacer()
                    }
                    Spacer()
                }.background(color.background).frame(width: 120, height: 50).foregroundColor(enabled ? color.text : color.faintText).cornerRadius(10).font(.title2).minimumScaleFactor(0.5)
            }.disabled(!enabled)
        }
    }
}

struct HandViewer: View {
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var traveller: TravellerViewModel
    @ObservedObject var bids: Auction
    @Binding var sitting: Seat
    @Binding var rotated: Int
    @Binding var stopEdit: Bool
    @Binding var editBidding: Bool
    @Binding var canEditBidding: Bool
    @Binding var analyseDD: Bool
    @Binding var allowDDAnalysis: Bool
    var showOptimal: Bool = true
    @State var analysis = DealAnalysis()
    @FocusState var focusedField : BiddingFocusField?
    
    var body: some View {
        
        VStack(spacing: 0) {
            Spacer().frame(height: 10)
            HStack {
                Spacer().frame(width: 10)
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        HandViewBoardDetails(board:$board, traveller: $traveller)
                        HandViewHand(state: state, board: $board, traveller: $traveller, sitting: $sitting, player: .partner, rotated: $rotated)
                        HandViewOptimum(state: state, board: $board, sitting: $sitting, analyseDD: $analyseDD, allowDDAnalysis: $allowDDAnalysis, editBidding: $editBidding)
                    }
                    HStack(spacing: 10) {
                        HandViewHand(state: state, board: $board, traveller: $traveller, sitting: $sitting, player: .lhOpponent, rotated: $rotated)
                        VStack(spacing: 0) {
                            if state.trickNumber > 0 {
                                HandViewPlay(state: state, board: $board, traveller: $traveller, sitting: $sitting, rotated: $rotated)
                            } else {
                                HandViewPoints(state: state, board: $board, sitting: $sitting, rotated: $rotated)
                            }
                        }.cornerRadius(6)
                        HandViewHand(state: state, board: $board, traveller: $traveller, sitting: $sitting, player: .rhOpponent, rotated: $rotated)
                    }
                    HStack(spacing: 10) {
                        BiddingViewer(state: state, bids: bids, focusedField: $focusedField, sitting: $sitting, boardNumber: $board.boardNumber, editBidding: $editBidding, canEditBidding: $canEditBidding, font: .title3)
                            .frame(maxWidth: .infinity)
                        HandViewHand(state: state, board: $board, traveller: $traveller, sitting: $sitting, player: .player, rotated: $rotated)
                            .frame(maxWidth: .infinity)
                        VStack {
                            ZStack {
                                Rectangle().fill(.clear)
                                VStack {
                                    HandViewContract(state: state, sitting: $sitting)
                                    if state.showClaim || (state.bidAnnounce == "" && state.totalCardsPlayed != 0) {
                                        HandViewTrickCount(state: state, traveller: $traveller, sitting: $sitting)
                                    } else if state.bidAnnounce != "" {
                                        HandViewBidAnnounce(state: state)
                                    } else if Scorecard.current.scorecard!.type.eventType == .teams {
                                        HandViewCrossImps(sitting: $sitting, traveller: $traveller)
                                    }
                                    Spacer()
                                    if !state.doubleDummy && traveller.contract.level != .passout && state.tricks.count > 0 {
                                        HandViewPlayerBar(state: state, board: $board, traveller: $traveller)
                                            .frame(height: 50)
                                    }
                                }.overlay(RoundedRectangle(cornerRadius: 4).stroke(Palette.separator.background,  lineWidth: 2))
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                Spacer().frame(width: 10)
            }
            Spacer().frame(height: 10)
        }
        .background(Palette.handTable.background)
        .ignoresSafeArea(.keyboard)
        .onChange(of: board.boardIndex, initial: true) {
            reflectChange()
        }
        .onChange(of: traveller, initial: false) {
            if state.ddState != .calculating && state.ddState != .needsRecalculate {
                reflectChange()
            }
        }
        .onTapGesture {
            stopEdit = true
        }
        .onChange(of: traveller.playData, initial: true) {
            bids.set(from: traveller.playData, sitting: sitting, dealer: board.dealer)
        }
        .task(id: board) {
            if board.doubleDummy.isEmpty || board.optimumScore == nil || board.optimumScore!.declarers.isEmpty, let vulnerability = board.vulnerability.ddsVulnerability {
                // Calculate double dummy table as it is missing
                await analysis.analyseDeal(pbn: state.deal.pbn, vulnerability: vulnerability)
                for declarer in Seat.validCases {
                    for suit in Suit.validCases {
                        if let made = analysis.table[suit]?[declarer], made != 0 {
                            board.doubleDummy[declarer, default: [:]][suit] = DoubleDummyViewModel(scorecard: Scorecard.current.scorecard!, board: board.boardIndex, declarer: declarer, suit: suit, made: made)
                        }
                    }
                }
                if let nsPar = analysis.par[.ns], let combined = nsPar.contracts.first, let declarer = combined.declarers.first {
                    if let tricksMade = analysis.table[combined.contract.suit]?[declarer] {
                        let made =  tricksMade - combined.contract.tricks
                        board.optimumScore = OptimumScore(contract: combined.contract, declarers: combined.declarers, made: made, nsPoints: nsPar.score)
                    }
                }
                state.ddChangeId = UUID()
                reflectChange()
            }
        }
    }
    
    func reflectChange() {
        state.trickNumber = 0
        state.cardsPlayed = 0
        state.deal = Deal(cards: board.hand, playData: traveller.playData)
        state.contract = traveller.contract
        state.declarer = traveller.declarer
        state.tricksMade = traveller.tricksMade
        state.constructTricks(playData: traveller.playData, declarer: traveller.declarer, trumps: traveller.contract.suit)
    }
}

struct HandViewBoardDetails: View {
    @Binding var board: BoardViewModel
    @Binding var traveller: TravellerViewModel
    
    var body: some View {
        ZStack {
            Rectangle().fill(.clear)
            HStack {
                Spacer().frame(width: 10)
                VStack {
                    Spacer().frame(height: 10)
                    HStack {
                        Text("Board:")
                        Spacer()
                    }
                    if Scorecard.current.scorecard!.isMultiSession {
                        HStack {
                            Text("Session:")
                            Spacer()
                        }
                    }
                    HStack {
                        Text("Dealer:")
                        Spacer()
                    }
                    HStack {
                        Text("Vul:")
                        Spacer()
                    }
                    HStack {
                        Text("Contract:")
                        Spacer()
                    }
                    if traveller.contract.level != .passout {
                        HStack {
                            Text("Declarer:")
                            Spacer()
                        }
                        HStack {
                            Text("Made:")
                            Spacer()
                        }
                    }
                    Spacer()
                }.foregroundColor(Palette.handTable.contrastText).frame(width: 100)
                Spacer().frame(width: 10)
                VStack {
                    Spacer().frame(height: 10)
                    HStack {
                        Text(board.boardNumberText)
                        Spacer()
                    }
                    if Scorecard.current.scorecard!.isMultiSession {
                        HStack {
                            Text("\(board.session)")
                            Spacer()
                        }
                    }
                    HStack {
                        Text("\(board.dealer.string)")
                        Spacer()
                    }
                    HStack {
                        Text("\(board.vulnerability.string)")
                        Spacer()
                    }
                    HStack {
                        Text("\(traveller.contract.colorCompact)")
                        Spacer()
                    }
                    if traveller.contract.level != .passout {
                        HStack {
                            Text("\(traveller.declarer.string)")
                            Spacer()
                        }
                        HStack {
                            Text(traveller.madeString)
                            Spacer()
                        }
                    }
                    Spacer()
                }
                .foregroundColor(Palette.handTable.text)
                Spacer().frame(width: 2)
            }.font(.title3).overlay(RoundedRectangle(cornerRadius: 4).stroke(Palette.separator.background, lineWidth: 2)).lineLimit(1).minimumScaleFactor(0.5)
        }
    }
}

struct HandViewBidAnnounce: View {
    let state: HandState
    
    var body: some View {
        if state.bidAnnounce != "" {
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    HStack {
                        Spacer().frame(width: 10)
                        VStack {
                            Spacer().frame(height: 10)
                            Text("Explanation:").foregroundColor(Palette.handTable.contrastText)
                            Text(state.bidAnnounce).foregroundColor(Palette.handTable.text)
                                .multilineTextAlignment(.center)
                            Spacer().frame(height: 10)
                        }
                        Spacer().frame(width: 10)
                    }.font(.title2)
                    Spacer()
                }
                Spacer()
            }
        }
    }
}

struct HandViewCrossImps: View {
    @Binding var sitting: Seat
    @Binding var traveller: TravellerViewModel
    
    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                let xImps = traveller.nsXImps * Float(sitting.pair == .ns ? 1 : -1)
                let xImpsFormatted = xImps.formatted(.number.sign(strategy: .always(includingZero: false)).precision(.fractionLength(1)))
                Text("\(xImpsFormatted) xImps")
                    .font(.title)
                Spacer()
            }
            Spacer()
        }
    }
}

struct HandViewHand: View {
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var traveller: TravellerViewModel
    @Binding var sitting: Seat
    @State var player: SeatPlayer
    @Binding var rotated: Int
    var background: PaletteColor = Palette.handCards
    var inDoubleDummy: Bool = false
    
    var body: some View {
        ZStack {
            Rectangle().fill(background.background).cornerRadius(6)
            VStack {
                ZStack {
                    Rectangle().fill(Palette.handPlayer.background).frame(height: 50)
                    HStack{
                        Spacer().frame(width: 10)
                        if actualPlayer == .unknown {
                            Spacer().frame(width: 40)
                            LeadingText("Complete")
                                .foregroundColor(Palette.handPlayer.contrastText)
                                .font(.title)
                        } else {
                            Text(actualPlayer.short)
                                .font(.title).bold()
                                .foregroundColor(Palette.handPlayer.text)
                                .frame(width: 30)
                            Spacer().frame(width: 10)
                            Text(name).font(.title)
                                .minimumScaleFactor(0.2)
                                .lineLimit(1)
                                .foregroundColor(Palette.handPlayer.contrastText)
                            Spacer()
                        }
                    }
                }
                ForEach((Suit.realSuits).reversed(), id: \.self) { suit in
                    HandViewSuit(state: state, board: $board, traveller: $traveller, suit: suit, sitting: $sitting, rotated: $rotated, player: player, background: background, inDoubleDummy: inDoubleDummy)
                }
                Spacer()
                
            }.cornerRadius(6)
        }
    }
    
    var actualPlayer: Seat {
        sitting.seatPlayer(player).offset(by: rotated)
    }
    
    var start: Int {
        (actualPlayer.rawValue - 1) * 4
    }
    
    var name: String {
        var name = "Unknown"
        if let ranking = traveller.ranking(seat: actualPlayer) {
            name = (ranking.players[actualPlayer] ?? name)
            if Scorecard.current.scorecard?.importSource == .bbo {
                if let realName = MasterData.shared.realName(bboName: name) {
                    name = realName
                }
            }
        }
        return name
    }
}

struct HandViewSuit: View {
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var traveller: TravellerViewModel
    @State var suit: Suit
    @Binding var sitting: Seat
    @Binding var rotated: Int
    @State var player: SeatPlayer
    var background: PaletteColor = Palette.handCards
    var inDoubleDummy: Bool = false
    
    var body: some View {
        VStack {
            let playScore = inDoubleDummy ? state.playScore : nil
            Spacer().frame(height: 4)
            HStack(spacing: 2) {
                Spacer().frame(width: 4)
                if !inDoubleDummy || (state.trickNumber < 13 || (state.trickNumber == 13 && state.cardsPlayed < 4)) {
                    Text(suit.colorString).font(.title2).minimumScaleFactor(0.2).frame(minWidth: 24)
                    Spacer().frame(width: 1)
                    if let cards = state.deal.hands[sitting.seatPlayer(player).offset(by: rotated)]?.xrefSuit[suit]?.cards {
                        if cards.reduce(false, {$0 || visible($1)}) {
                            ForEach(0..<cards.count, id: \.self) { index in
                                if visible(cards[index]) {
                                    let card = cards[index]
                                    let isOptimal = playScore?.isOptimal(card) ?? false
                                    let isDivergent = (state.diverged?.actualPlayed == card) && (state.totalCardsPlayed == state.divergedCardsPlayed)
                                    Text(card.rankString)
                                        .if(inDoubleDummy && playScore != nil) { view in
                                            view
                                                .frame(width: 30, height: 30)
                                                .palette(isOptimal ? .banner : (isDivergent ? .highlightTile : .clear))
                                                .cornerRadius(15)
                                                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                                                        .stroke(.black, lineWidth: card == state.ddSelected || (state.ddSelected == nil && card == state.nextCard) ? 3 : 0)
                                                )
                                        }
                                        .font(.title2)
                                        .minimumScaleFactor(0.2)
                                        .id(playScore)
                                        .id(state.ddChangeId)
                                        .if(playScore != nil && !isOptimal) { view in
                                            view.frame(width: 30)
                                        }
                                        .onTapGesture {
                                            if (playScore?.tricksByCard[card] ?? -1) > 0 {
                                                state.ddSelected = card
                                            }
                                        }
                                }
                            }
                        } else {
                            Text("A").font(.title2).minimumScaleFactor(0.2).foregroundColor(.clear)
                        }
                    }
                }
                Spacer()
            }
            .onChange(of: state.totalCardsPlayed) {
                state.ddSelected = nil
            }
        }
    }
    
    func visible(_ card: Card) -> Bool {
        if let sequence = card.data as? Int {
            return sequence > state.totalCardsPlayed
        } else {
            return true
        }
    }
}

struct HandViewPoints : View {
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var sitting: Seat
    @Binding var rotated: Int
    
    var body: some View {
        VStack {
            Centered(state: state, sitting: $sitting, player: .partner)
                .frame(height: 20)
            Spacer()
            HStack {
                Centered(state: state, sitting: $sitting, player: .lhOpponent).fixedSize()
                    .frame(width: 20, height: 140).rotationEffect(.degrees(-90))
                Spacer()
                VStack {
                    let isRotated = (rotated % 2 != 0)
                    Spacer()
                    if !isRotated {
                        Rectangle().frame(width: 2, height: 30)
                    }
                    Spacer().frame(height: 10)
                    HStack {
                        if isRotated {
                            Rectangle().frame(width: 20, height: 2)
                        }
                        HStack {
                            let hcp = (state.deal.hands[sitting]?.hcp ?? 0) + (state.deal.hands[sitting.partner]?.hcp ?? 0)
                            Spacer()
                            if isRotated {
                                VStack {
                                    Text("\(hcp)")
                                    Text("HCP")
                                }
                            } else {
                                Text("\(hcp) HCP")
                            }
                            Spacer()
                        }
                        .font(defaultFont)
                        if isRotated {
                            Rectangle().frame(width: 20, height: 2)
                        }
                    }
                    Spacer().frame(height: 10)
                    if !isRotated {
                        Rectangle().frame(width: 2, height: 30)
                    }
                    Spacer()
                }
                Spacer()
                Centered(state: state, sitting: $sitting, player: .rhOpponent).fixedSize()
                    .frame(width: 20, height: 140).rotationEffect(.degrees(90))
            }
            Spacer()
            Centered(state: state, sitting: $sitting, player: .player)
                .frame(height: 20)
        }
        .foregroundColor(Palette.handTable.contrastText)
    }
    
    struct Centered: View {
        let state: HandState
        @Binding var sitting: Seat
        @State var player: SeatPlayer
        
        var body: some View {
            HStack {
                if let hand = state.deal.hands[sitting.seatPlayer(player)] {
                    Spacer()
                    Text("\(hand.hcp) HCP")
                    Spacer().frame(width: 20)
                    Text(hand.shape)
                    Spacer()
                }
            }
            .minimumScaleFactor(0.75)
            .foregroundColor(Palette.handTable.text)
        }
    }
}

struct HandViewPlayerBar: View {
    @Environment(\.presentationMode) var presentationMode: Binding<PresentationMode>
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var traveller: TravellerViewModel
    @State var sliderValue = 0.0
    var inDoubleDummy = false
    
    var body: some View {
        VStack {
            let points = (inDoubleDummy ? state.maxCards : state.tricks.count)
            Spacer()
            HStack {
                Spacer()
                if state.tricks.count > 0 && (!state.doubleDummy || state.ddState == .ready) {
                    
                    // Current played is between 0 and 52
                    
                    HandViewPlayerButton(name: inDoubleDummy ? "backward" : "arrowtriangle.backward", disabled: { state.totalCardsPlayed == 0 }) {
                        // Back a trick
                        state.bidAnnounce = ""
                        state.showClaim = false
                        set(visible: false)
                        if state.trickNumber == 1 {
                            // Go to 0 played
                            state.cardsPlayed = 0
                        } else {
                            // Go to the end of the previous trick
                            state.cardsPlayed = 4
                            state.trickNumber -= 1
                        }
                        Utility.executeAfter(delay: 0.1) {
                            state.animateTrick = true
                        }
                    }
                    Spacer().frame(width: 10)
                    
                    if inDoubleDummy {
                        HandViewPlayerButton(name: "backward.frame", disabled: {state.totalCardsPlayed == 0 }) {
                            // Back a card
                            state.bidAnnounce = ""
                            state.showClaim = false
                            set(visible: true)
                            if state.cardsPlayed <= 1 {
                                // Go to end of previous trick
                                state.cardsPlayed = 4
                                state.trickNumber -= 1
                            } else {
                                state.cardsPlayed -= 1
                            }
                        }
                    }
                    Spacer().frame(width: 6)
                    
                    Slider(value: $sliderValue, in: 0...Double(points), step: 1.0, onEditingChanged: { editing in
                        if !editing {
                            if inDoubleDummy {
                                if sliderValue == Double(points) {
                                    state.totalCardsPlayed = 53
                                } else if state.totalCardsPlayed != Int(sliderValue) {
                                    state.totalCardsPlayed = Int(sliderValue)
                                }
                            } else {
                                if state.trickNumber != Int(sliderValue) {
                                    state.trickNumber = Int(sliderValue)
                                    state.cardsPlayed = (sliderValue == 0 ? 0 : 4)
                                    set(visible: state.trickNumber > 0)
                                    state.bidAnnounce = ""
                                    state.showClaim = state.claimIsShown
                                }
                            }
                        }
                    })
                    
                    if inDoubleDummy {
                        Spacer().frame(width: 6)
                        HandViewPlayerButton(name: "forward.frame", disabled: { state.totalCardsPlayed == 52 }) {
                            // Forward 1 card
                            state.bidAnnounce = ""
                            state.showClaim = state.claimIsShown
                            set(visible: true)
                            state.trickNumber = max(1, state.trickNumber)
                            if state.cardsPlayed == 4 {
                                state.cardsPlayed = 1
                                state.trickNumber += 1
                            } else {
                                state.cardsPlayed += 1
                            }
                        }
                    }
                    
                    Spacer().frame(width: 10)
                    HandViewPlayerButton(name: inDoubleDummy ? "forward" : "arrowtriangle.forward", disabled: { state.totalCardsPlayed == 52 }) {
                        // Forward 1 trick
                        state.bidAnnounce = ""
                        state.showClaim = state.claimIsShown
                        set(visible: false)
                        if state.totalCardsPlayed == 0 {
                            // Go to the end of trick 1
                            state.trickNumber = 1
                            state.cardsPlayed = 4
                        } else if state.cardsPlayed != 4 {
                            // Go to the end of this trick
                            state.cardsPlayed = 4
                        } else {
                            // Move forward a trick
                            state.trickNumber += 1
                        }
                        Utility.executeAfter(delay: 0.1) {
                            state.animateTrick = true
                        }
                    }
                    Spacer()
                }
            }
            Spacer()
        }
        .onChange(of: state.totalCardsPlayed, initial: false) {
            if state.trickNumber == 0 { state.cardsPlayed = 0 }
            let setPoints = (inDoubleDummy ? ( state.trickNumber == 0 ? 0 : (((state.trickNumber - 1) * 4) + state.cardsPlayed)) : state.totalCardsPlayed == 0 ? 0 : state.trickNumber)
            if sliderValue != Double(setPoints) {
                sliderValue = Double(setPoints)
            }
        }
    }
    
    func set(visible value: Bool) {
        for index in 0..<state.visible.count {
            state.visible[index] = value
        }
    }
    
    func HandViewPlayerButton(name: String, disabled: (()->(Bool))? = { false }, action: @escaping ()->()) -> some View {
        
        VStack {
            let enabled = !(disabled?() ?? false)
            Button {
                action()
            } label: {
                Image(systemName: name).font(.title).foregroundColor((enabled ? Palette.listButton : Palette.disabledButton).background)
            }.disabled(!enabled)
        }
    }
}

struct HandViewPlay : View {
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var traveller: TravellerViewModel
    @Binding var sitting: Seat
    @Binding var rotated: Int
    let interval = 0.2
    let duration = 0.1
    let height = 75.0
    let width = 55.0
    
    var body: some View {
        ZStack {
            Rectangle().fill(.clear)
            if !state.tricks.isEmpty {
                let trick = state.tricks[max(0, state.trickNumber - 1)]
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    HStack(spacing: 0) {
                        if state.visible[SeatPlayer.partner.rawValue] {
                            let cardNumber = trick.onLead.offset(to: sitting.partner.offset(by: rotated))
                            if cardNumber < trick.cards.count {
                                let card = trick.cards[cardNumber]
                                if let sequence = card.data as? Int, sequence <= state.totalCardsPlayed {
                                    HStack(spacing: 0) {
                                        Spacer(minLength: 0)
                                        Text(trick.cards[cardNumber].colorString)
                                        Spacer(minLength: 0)
                                    }
                                    .frame(width: width, height: height)
                                    .background(Palette.card.background)
                                    .cornerRadius(4)
                                    .transition(.opacity)
                                    .lineLimit(1)
                                }
                            }
                        }
                    }
                    .frame(width: width, height: height)
                    Spacer().frame(height: 2)
                    HStack {
                        Spacer()
                        HStack(spacing: 0) {
                            if state.visible[SeatPlayer.lhOpponent.rawValue] {
                                let cardNumber = trick.onLead.offset(to: sitting.leftOpponent.offset(by: rotated))
                                if cardNumber < trick.cards.count {
                                    let card = trick.cards[cardNumber]
                                    if let sequence = card.data as? Int, sequence <= state.totalCardsPlayed {
                                        HStack(spacing: 0) {
                                            Spacer(minLength: 0)
                                            Text(trick.cards[cardNumber].colorString)
                                            Spacer(minLength: 0)
                                        }
                                        .frame(width: width, height: height)
                                        .background(Palette.card.background)
                                        .cornerRadius(4)
                                        .transition(.opacity)
                                        .lineLimit(1)
                                    }
                                }
                            }
                        }.frame(width: width, height: height)
                        Spacer().frame(width: width + 12)
                        HStack(spacing: 0) {
                            if state.visible[SeatPlayer.rhOpponent.rawValue] {
                                let cardNumber = trick.onLead.offset(to: sitting.rightOpponent.offset(by: rotated))
                                if cardNumber < trick.cards.count {
                                    let card = trick.cards[cardNumber]
                                    if let sequence = card.data as? Int, sequence <= state.totalCardsPlayed {
                                        HStack(spacing: 0) {
                                            Spacer(minLength: 0)
                                            Text(trick.cards[cardNumber].colorString)
                                            Spacer(minLength: 0)
                                        }
                                        .frame(width: width, height: height)
                                            .background(Palette.card.background)
                                            .cornerRadius(4)
                                            .transition(.opacity)
                                            .lineLimit(1)
                                    }
                                }
                            }
                        }.frame(width: width, height: height)
                        Spacer()
                    }
                    Spacer().frame(height: 2)
                    HStack {
                        HStack(spacing: 0) {
                            if state.visible[SeatPlayer.player.rawValue] {
                                let cardNumber = trick.onLead.offset(to: sitting.offset(by: rotated))
                                if cardNumber < trick.cards.count {
                                    let card = trick.cards[cardNumber]
                                    if let sequence = card.data as? Int, sequence <= state.totalCardsPlayed {
                                        HStack(spacing: 0) {
                                            Spacer(minLength: 0)
                                            Text(trick.cards[cardNumber].colorString)
                                            Spacer(minLength: 0)
                                        }
                                        .frame(width: width, height: height)
                                        .background(Palette.card.background)
                                        .cornerRadius(4)
                                        .transition(.opacity)
                                        .lineLimit(1)
                                    }
                                }
                            }
                        }.frame(width: width, height: height)
                    }
                    Spacer(minLength: 0)
                }
                .font(playingCardFont).bold()
            }
        }
        .onChange(of: state.animateTrick) {
            if state.animateTrick {
                state.animateTrick = false
                animateTrick()
            }
        }
    }
    
    func animateTrick() {
        let start = sitting.offset(by: rotated).offset(to: state.tricks[max(0, state.trickNumber - 1)].onLead)
        for index in 0..<state.visible.count {
            state.visible[index] = false
        }
        withAnimation(.linear(duration: duration).delay(interval * 0)) {
            state.visible[start % 4] = true
        }
        withAnimation(.linear(duration: duration).delay(interval * 1)) {
            state.visible[(start + 1) % 4] = true
        }
        withAnimation(.linear(duration: duration).delay(interval * 2)) {
            state.visible[(start + 2) % 4] = true
        }
        withAnimation(.linear(duration: duration).delay(interval * 3)) {
            state.visible[(start + 3) % 4] = true
        }
    }
}

struct HandViewContract: View {
    // Uses the state for the contract and declarer
    // This will be the DD contract and declarer when
    // in DD analysis mode
    
    let state: HandState
    @Binding var sitting: Seat
    
    var body: some View {
        HStack {
            Spacer()
            Spacer().frame(width: 2)
            VStack {
                Spacer().frame(height: 30)
                VStack {
                    HStack {
                        Spacer()
                        Text(state.contract.colorCompact)
                        if state.contract.level != .passout {
                            HStack(spacing: 0) {
                                Text("\(state.declarer.short) ")
                                Text(state.madeString)
                            }
                        }
                        Spacer()
                    }
                    .foregroundColor(Palette.handTable.text).bold().font(bannerFont)
                    .frame(height: 40)
                    
                    if state.contract.level != .passout && state.bidAnnounce.isEmpty && state.totalCardsPlayed == 0 {
                        Spacer().frame(height: 10)
                        HStack {
                            if sitting.pair != state.declarer.pair {
                                Text("Defence")
                            } else if sitting == state.declarer {
                                Text("Declarer")
                            } else {
                                Text("Dummy")
                            }
                        }
                        .foregroundColor(Palette.handTable.contrastText).font(defaultFont)
                        .frame(height: 40)
                    }
                    Spacer().frame(height: 20)
                }
            }
            .foregroundColor(Palette.handTable.contrastText)
        }
        .font(.title2)
        .minimumScaleFactor(0.8)
        .lineLimit(1)
    }
}

struct HandViewTrickCount: View {
    let state: HandState
    @Binding var traveller: TravellerViewModel
    @Binding var sitting: Seat
    
    var body: some View {
        HStack {
            Spacer()
            Spacer().frame(width: 2)
            VStack {
                Spacer().frame(height: 10)
                if !state.doubleDummy && (state.showClaim || state.totalCardsPlayed == 52) {
                    Text("\(Values.trickOffset + traveller.contractLevel + traveller.made) tricks \(state.trickNumber != 0 && state.trickNumber < 13 ? "agreed" : "made")").foregroundColor(Palette.handTable.text).bold()
                    Spacer().frame(height: 10)
                    Text((traveller.made == 0 ? "Made exactly" : (traveller.made < 0 ? "Down " : "Made plus ") + "\(abs(traveller.made))"))
                } else if state.totalCardsPlayed > 0  {
                    let trick = state.tricks[max(0, state.trickNumber - 1)]
                    HStack {
                        Spacer()
                        Text("Tricks made").foregroundColor(Palette.handTable.text).bold()
                        Spacer()
                    }
                    Spacer().frame(height: 10)
                    HStack {
                        Spacer()
                        HStack {
                            Text("Declarer: ")
                            Spacer()
                        }.frame(width: 100)
                        Text("\(traveller.declarer.pair == .ns ?  trick.nsTricks : trick.trickNumber - trick.nsTricks)")
                        Spacer()
                    }
                    HStack {
                        Spacer()
                        HStack {
                            Text("Defence: ")
                            Spacer()
                        }.frame(width: 100)
                        Text("\(traveller.declarer.pair == .ew ?  trick.nsTricks : trick.trickNumber - trick.nsTricks)")
                        Spacer()
                    }
                }
                Spacer()
            }
            .foregroundColor(Palette.handTable.contrastText)
            Spacer()
        }
        .font(.body)
    }
}

struct HandViewOptimum: View {
    let state: HandState
    @Binding var board: BoardViewModel
    @Binding var sitting: Seat
    @Binding var analyseDD: Bool
    @Binding var allowDDAnalysis: Bool
    @Binding var editBidding: Bool
    
    var body: some View {
        ZStack {
            Rectangle().fill(.clear)
            HStack {
                Spacer().frame(width: 4)
                VStack {
                    Spacer().frame(height: 5)
                    if !board.doubleDummy.isEmpty {
                        HStack {
                            Spacer().frame(width: 10)
                            Text("").frame(width: 22, height: 22)
                            ForEach(Suit.validCases, id: \.self) { suit in
                                Spacer()
                                Text(suit.colorString).frame(width: 22, height: 22).font(suit == .noTrumps ? .title3 : .title)
                            }
                            Spacer().frame(width: 10)
                        }
                        Spacer().frame(height: 10)
                        ForEach([Seat.north, Seat.south, Seat.east, Seat.west], id: \.self) { declarer in
                            HStack {
                                Spacer().frame(width: 10)
                                Text(declarer.short).frame(width: 22, height: 22).font(.title2).bold()
                                ForEach(Suit.validCases, id: \.self) { suit in
                                    Spacer()
                                    let made = board.doubleDummy[declarer]?[suit]?.tricks ?? 0
                                    Text(made >= 7 ? "\(made - Values.trickOffset)" : "-").frame(width:20)
                                        .frame(width: 22, height: 22)
                                        .if(suit == state.contract.suit && declarer == state.declarer) { view in
                                            view
                                                .palette(.banner)
                                                .cornerRadius(15)
                                        }
                                }
                                .foregroundColor(Palette.handTable.text)
                                Spacer().frame(width: 10)
                            }
                            .frame(height: 20)
                            .font(.title3)
                        }
                        if let optimumScore = board.optimumScore {
                            Spacer().frame(minHeight: 0, maxHeight: 20)
                            HStack(spacing: 0) {
                                Spacer().frame(width: 10)
                                Text("Par:  ")
                                    .foregroundColor(Palette.handTable.contrastText).bold()
                                Text("\(optimumScore.contract.colorCompact)\(Scorecard.madeString(made: optimumScore.made))  \(optimumScore.declarers.map({$0.short}).joined()) ")
                                Text("\(String(format: "%+d", (sitting.pair == .ns ? 1 : -1) * optimumScore.nsPoints))")
                                    .foregroundColor(Palette.handTable.contrastText)
                                Spacer()
                            }.font(.title3)
                        }
                    }
                    Spacer(minLength: 0)
                    if allowDDAnalysis && !editBidding {
                        Button {
                            analyseDD = true
                            allowDDAnalysis = false
                        } label: {
                            CenteredText("Analyse")
                                .lineLimit(2)
                                .font(defaultFont)
                                .underline()
                                .minimumScaleFactor(0.6)
                                .foregroundColor(Palette.handTable.themeText)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .minimumScaleFactor(0.5).overlay(RoundedRectangle(cornerRadius: 4).stroke(Palette.separator.background,  lineWidth: 2)).lineLimit(1)
            }
            .id(state.ddChangeId)
        }
    }
}
