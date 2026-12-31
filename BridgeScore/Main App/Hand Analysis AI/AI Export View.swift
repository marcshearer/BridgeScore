//
//  AI Export View.swift
//  BridgeScore
//
//  Created by Marc Shearer on 26/12/2026.
//

import SwiftUI

enum AIExportPageType {
    case only
    case first
    case continuation
}


struct AIBoardPdfSheetView : View {
    var width: CGFloat
    var height: CGFloat
    @State var state = HandState()
    var board: BoardViewModel
    var traveller: TravellerExtension
    var bids: Auction
    var perspective: AIPerspective
    var playerName: String
    var pageType: AIExportPageType = .only
    @State var aiAnalysis: AIAnalysisViewModel? = nil
    @State private var overlayAnalysis: OverlayAnalysis? = nil
    @State var model: String = ""
    
    @State var travellers: [TravellerExtension] = []
    @State var summaryList: [TravellerSummary] = []
    
    let map: [String: [NSAttributedString.MarkdownAttributeType]] = ["**": [.bold, .big],
                                                                     "@@": [.color]]
    
    var body: some View {
        
        VStack(spacing: 16) {
            let scorecard = Scorecard.current.scorecard!
            let scoreType = scorecard.type.boardScoreType
            let sitting = state.sitting
            let score = sitting.pair == .ns ? traveller.nsScore : scorecard.type.invertScore(score: traveller.nsScore)
            Spacer().frame(height: 20)
            HStack {
                Spacer()
                HStack {
                    if perspective == .wholeField {
                        let format = scorecard.desc.count > 25 ? "dd/MM/YYYY" : "dd MMMM yyyy"
                        Text("\(scorecard.desc) - \(scorecard.date.toString(format: format, localized: false))")
                    }
                    Text("Board: \(board.boardNumberText)")
                    if perspective != .wholeField {
                        Text("  -  \(sitting == traveller.declarer ? "Declarer" : (sitting == traveller.declarer.partner ? "Dummy" : "Defence"))")
                        Spacer()
                        Text("\(traveller.contract.colorCompact)\(traveller.declarer.short) \(state.madeString)")
                        Spacer()
                        Text("\(scoreType.prefix(score: score))\(score.toString(places: min(1, scoreType.places)))\(scoreType.suffix)")
                    }
                }
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(width: 700)
                Spacer()
            }
            .font(defaultFont).bold()
            Spacer().frame(height: 20)
            
            if pageType != .continuation {
                HStack {
                    Spacer()
                    HandViewer(state: state, board: Binding.constant(board), traveller: Binding.constant(traveller), bids: bids, sitting: Binding.constant(sitting), rotated: Binding.constant(0), stopEdit: Binding.constant(false), editBidding: Binding.constant(false), canEditBidding: Binding.constant(false), overlayAnalysis: $overlayAnalysis, showOptimal: true)
                        .frame(width: 700, height: 700)
                    Spacer()
                }
                Spacer().frame(height: 30)
            }
            
            Spacer(minLength: 0).frame(minHeight: 0, maxHeight: 10)
            HStack {
                Spacer()
                VStack(spacing: 0) {
                    HStack {
                        Spacer().frame(minWidth: 30, maxWidth: 50)
                        Spacer().frame(width: 10)
                        Text("Travellers" + (pageType == .continuation ? " Continued" : ""))
                    }
                    .font(defaultFont).bold()
                    Spacer().frame(height: 20)
                    
                    let columns = [GridItem(.fixed(50), spacing: 0),
                                   GridItem(.flexible(minimum: 90), spacing: 0),
                                   GridItem(.fixed(70), spacing: 0),
                                   GridItem(.fixed(90), spacing: 0),
                                   GridItem(.fixed(90), spacing: 0),
                                   GridItem(.fixed(100), spacing: 0),
                                   GridItem(.fixed(90), spacing: 0),
                                   GridItem(.fixed(100), spacing: 0)]
                    LazyVGrid(columns: columns, spacing: 0) {
                        GridRow {
                            CenteredText("")
                            CenteredText("Contract")
                            CenteredText("By")
                            CenteredText("Lead")
                            CenteredText("Made")
                            HStack {
                                Spacer()
                                Text(sitting.pair.short)
                            }
                            if scorecard.type.eventType != .teams || scorecard.type.headToHead {
                                HStack {
                                    Spacer()
                                    Text("\(sitting.pair.short)\(scorecard.type.boardScoreType.suffix)")
                                }
                            } else {
                                TrailingText("xImps")
                            }
                            Text("")
                        }
                        .foregroundColor(Palette.tile.text).bold()
                        .frame(height: 25)
                    }
                    LazyVGrid(columns: columns, spacing: 3) {
                        ForEach(summaryList) { summary in
                            GridRow {
                                CenteredText(summary.frequency == 1 ? "" : "x\(summary.frequency)")
                                CenteredAttributedText(summary.contractStringPlus)
                                CenteredText(summary.declarer.short)
                                CenteredAttributedText(summary.leadStringPlus)
                                CenteredText(summary.madeString)
                                TrailingText(summary.pointsString)
                                if scorecard.type.eventType != .teams || scorecard.type.headToHead {
                                    TrailingText(summary.scoreString)
                                } else {
                                    if  summary.isPlayer || summary.isTeam {
                                        let sitting = (summary.isPlayer ? sitting : sitting.equivalent)
                                        TrailingText(summary.xImpsString(sitting: sitting))
                                    } else {
                                        Text("")
                                    }
                                }
                                CenteredText((perspective == .personal ? (summary.isPlayer && summary.isTeam ? "Us & Team" : (summary.isPlayer ? "Us" : (summary.isTeam ? "Team" : ""))) : ""))
                            }
                            .frame(height: 25)
                            .palette(perspective == .wholeField || scorecard.type.headToHead ? .background : (summary.isPlayer ? .alternate : (summary.isTeam ? .subtle : .background)))
                            .foregroundColor(summary.made >= 0 ? Palette.background.text : Palette.background.faintText)
                        }
                    }
                }
                .frame(width: 600)

                Spacer()
            }

            if let aiAnalysis, pageType != .first {
                Spacer().frame(height: 30)
                HStack {
                    Spacer().frame(minWidth: 30, maxWidth: 50)
                    Image(systemName: "sparkles")
                    Spacer().frame(width: 10)
                    Text("AI Analysis")
                }
                .font(defaultFont).bold()
                HStack {
                    Spacer().frame(width: 40)
                    let attributedResults = AttributedString(NSAttributedString(markdown: aiAnalysis.text.replacing("♦", with: "@@♦@@").replacing("♥", with: "@@♥@@"), font: UIFont.systemFont(ofSize: 20), bigFont: UIFont.systemFont(ofSize: 25), color: UIColor.red, map: map))
                    Text(attributedResults)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer().frame(width: 40)
                }
            }
            
            Spacer()
        }
        .foregroundColor(.black)
        .frame(width: width, height: height)
        .palette(.background)
    }
}
