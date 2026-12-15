//
//  DD Analysis View.swift
//  BridgeScore
//
//  Created by Marc Shearer on 14/12/2026.
//

import SwiftUI

struct DDAnalysisView : View {
    @Binding var board: BoardViewModel
    @Binding var traveller: TravellerViewModel
    var completion: ()->()
    
    @State var visible: [Bool] = Array(repeating: true, count: 52)
    @State var declarer: Seat = .unknown
    @State var contract: Contract = Contract()
    @State var deal = Deal()
    @State var pbn = ""
    @State var sitting: Seat = .unknown
    @State var analysis = DealAnalysis()
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: bannerHeight + bannerBottom)
            VStack(spacing: 0) {
                DDAnalysisContractView(contract: $contract, declarer: $declarer)
                Spacer().frame(height: 60)
                DDAnalysisExpectedView(analysis: analysis, contract: contract, declarer: $declarer)
                Spacer().frame(height: 60)
                DDAnalysisHandView(traveller: $traveller, sitting: $sitting, deal: $deal, visible: $visible)
                Spacer()
                HStack(spacing: 0) {
                    Spacer()
                    BiddingEditorButton(text: "Cancel") {
                        completion()
                    }
                    Spacer()
                }
                Spacer().frame(height: 200)
            }
        }
        .task {
            contract.copy(from: traveller.contract)
            declarer = traveller.declarer
            deal = Deal(cards: board.hand, playData: traveller.playData)
            sitting = declarer.seatPlayer(.lhOpponent)
            pbn = deal.pbn
            if let vulnerability = board.vulnerability.ddsVulnerability {
                await analysis.analyseDeal(pbn: pbn, vulnerability: vulnerability)
            }
        }
    }
}

struct DDAnalysisContractView : View {
    @Binding var contract: Contract
    @Binding var declarer: Seat
    var font: Font = .title2
    
    var body: some View {
        DDAnalysisWrapperView {
            HStack {
                Spacer().frame(width: 50)
                Text("Contract:   " + contract.colorString + " by " + declarer.string)
                Spacer().frame(width: 40)
                CustomButton(text: "Change", color: .highlightButton) {
                    
                }
                Spacer().frame(width: 50)
            }
            .frame(height: 60)
            .font(font)
        }
    }
}

struct DDAnalysisExpectedView : View {
    let analysis: DealAnalysis
    let contract: Contract
    @Binding var declarer: Seat
    var font: Font = .title2
    
    var body: some View {
        DDAnalysisWrapperView {
            HStack {
                Spacer().frame(width: 50)
                let making = analysis.table[contract.suit]?[declarer] ?? 0
                Text("Double dummy predicts making \(making) trick\(making == 1 ? "" : "s")")
                Spacer()
            }
            .frame(height: 60)
            .font(font)
        }
    }
}

struct DDAnalysisHandView : View {
    @Binding var traveller: TravellerViewModel
    @Binding var sitting: Seat
    @Binding var deal: Deal
    @Binding var visible: [Bool]
    
    var body: some View {
        DDAnalysisWrapperView {
            VStack {
                HStack{
                    Spacer().frame(width: 10)
                    Text(sitting.short).font(.title).bold()
                        .foregroundColor(Palette.handPlayer.text)
                    Spacer().frame(width: 10)
                    Text(name).font(.title)
                        .minimumScaleFactor(0.2).lineLimit(1)
                        .foregroundColor(Palette.handPlayer.contrastText)
                    Spacer()
                }
                .frame(height: 50)
                .background(Palette.handPlayer.background)
                ForEach((Suit.realSuits).reversed(), id: \.self) { suit in
                    DDAnalysisHandSuitView(traveller: $traveller, suit: suit, deal: $deal, sitting: $sitting, visible: $visible)
                }
                Spacer()
            }
        }
        .frame(width: 300, height: 250)
    }
       
    var name: String {
        var name = "Unknown"
        if let ranking = traveller.ranking(seat: sitting) {
            name = (ranking.players[sitting] ?? name)
            if Scorecard.current.scorecard?.importSource == .bbo {
                if let realName = MasterData.shared.realName(bboName: name) {
                    name = realName
                }
            }
        }
        return name
    }
}

struct DDAnalysisHandSuitView: View {
    @Binding var traveller: TravellerViewModel
    @State var suit: Suit
    @Binding var deal: Deal
    @Binding var sitting: Seat
    @Binding var visible: [Bool]
    
    var body: some View {
        VStack {
            Spacer().frame(height: 4)
            HStack(spacing: 2) {
                Spacer().frame(width: 4)
                Text(suit.colorString).font(.title2).minimumScaleFactor(0.2).frame(minWidth: 24)
                Spacer().frame(width: 1)
                if let cards = deal.hands[sitting]?.xrefSuit[suit]?.cards {
                    if cards.reduce(false, {$0 || visible($1)}) {
                        ForEach(0..<cards.count, id: \.self) { index in
                            if visible(cards[index]) {
                                Text(cards[index].rankString).font(.title2).minimumScaleFactor(0.2)
                            }
                        }
                    } else {
                        Text("A").font(.title2).minimumScaleFactor(0.2).foregroundColor(.clear)
                    }
                }
                Spacer()
            }
        }
    }
    
    func visible(_ card: Card) -> Bool {
        return true
    }
}

struct DDAnalysisPlayerView : View {
    @Binding var traveller: TravellerViewModel
    @Binding var sitting: Seat
    @Binding var deal: Deal
    @Binding var visible: [Bool]
    
    var body: some View {
        DDAnalysisWrapperView {
            Text("")
        }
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
