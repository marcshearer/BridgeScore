//
//  AI PDF Container.swift
//  BridgeScore
//
//  Created by Marc Shearer on 26/12/2026.
//

import SwiftUI
import UniformTypeIdentifiers

class PDFExport {
    
    @MainActor @discardableResult static func exportSessionPDF(filename: String, perspective: AIPerspective, playerName: String = "", includeAll: Bool = true, includeBelow: Int = 0) async -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        var state = HandState()
        var cached: AIAnalysisViewModel? = nil
        
        var model: String = ""
        
        @State var travellers: [TravellerExtension] = []
        @State var summary: [TravellerSummary] = []
        
        // Standard A4 size in points (595 x 842)
        let scale = 0.5
        let width: CGFloat = 595 / scale
        let height: CGFloat = 842 / scale
        var pageRect = CGRect(x: 0, y: 0, width: width, height: height)
        if let pdf = CGContext(url as CFURL, mediaBox: &pageRect, nil) {
            
            for (boardIndex, board) in Scorecard.current.boards.sorted(by: {$0.0 < $1.0}) { // .filter({$0.0 == 22}) {
                var traveller: TravellerViewModel?
                var sitting: Seat?
                if perspective == .personal {
                    (_, traveller, sitting) = Scorecard.getBoardTraveller(for: playerName, boardIndex: boardIndex) ?? (nil, nil, nil)
                } else {
                    // Whole field - any traveller - sitting south
                    traveller = Scorecard.current.travellerList.first(where: ({$0.boardIndex == boardIndex}))
                    sitting = .south
                }
                
                if let traveller, let sitting {
                    let scorecard = Scorecard.current.scorecard!
                    let score = sitting.pair == .ns ? traveller.nsScore : scorecard.type.invertScore(score: traveller.nsScore)
                    if includeAll || score < Float(includeBelow) {
                        let playerName = traveller.ranking(seat: sitting)!.players[sitting]!
                        reflectChange(board: board, traveller: traveller, sitting: sitting)
                        let travellers = buildTravellers(board: board, myTraveller: traveller, sitting: sitting)
                        let summaryList = buildSummary(board: board, myTraveller: traveller, travellers: travellers)
                        let auction = Auction(playData: traveller.playData, sitting: sitting, dealer: board.dealer)
                        
                        (state, _, cached, model, _) = await AIAnalysisView.updateState(state: state, traveller: traveller, perspective: perspective, playerName: playerName, sitting: sitting, alwaysReturnCached: true)
                        
                        let pages = (summaryList.count > 20 ? 2 : 1)
                        for page in 1...pages {
                            let pageType: AIExportPageType = (pages == 1 ? .only : (page == 1 ? .first : .continuation))
                            let summaryList = (pages == 0 ? summaryList : (page == 1 ? Array(summaryList.prefix(20)) : Array(summaryList.suffix(summaryList.count - 20))))
                            let pageView = AIBoardPdfSheetView(width: width, height: height, state: state, board: board, traveller: TravellerExtension(scorecard: Scorecard.current.scorecard!, traveller: traveller), bids: auction, perspective: perspective, playerName: playerName, pageType: pageType, aiAnalysis: cached, model: model, travellers: travellers, summaryList: summaryList)
                            
                            let renderer = ImageRenderer(content: pageView)
                            renderer.render { _, context in
                                pdf.beginPDFPage(nil)
                                context(pdf)
                                pdf.endPDFPage()
                            }
                        }
                    }
                }
            }
            pdf.closePDF()
            return url
        } else {
            return nil
        }
        
        func buildTravellers(board: BoardViewModel, myTraveller: TravellerViewModel, sitting: Seat) -> [TravellerExtension] {
            var result: [TravellerExtension] = []
            for traveller in Scorecard.current.travellers(board: board.boardIndex) {
                result.append(TravellerExtension(scorecard: Scorecard.current.scorecard!, traveller: traveller))
            }
            let headToHead = (Scorecard.current.scorecard!.type.players == 4 && travellers.count <= 2)
            return result.sorted(by: {headToHead ? ($0 == myTraveller) : TravellerExtension.sort($0, $1, sitting: sitting)})
        }
        
        func buildSummary(board: BoardViewModel, myTraveller: TravellerViewModel, travellers: [TravellerExtension]) -> [TravellerSummary] {
            var result: [TravellerSummary] = []
            for traveller in travellers {
                let summary = TravellerSummary(board: board, traveller: traveller, sitting: board.table!.sitting)
                if let existing = result.first(where: {$0 == summary}) {
                    existing.frequency += 1
                    if !existing.levelRange && existing.contract.level != summary.contract.level {
                        existing.levelRange = true
                        existing.contract.level = ContractLevel(rawValue: min(existing.contract.level.rawValue, summary.contract.level.rawValue))!
                    }
                    if existing.lead != summary.lead {
                        existing.leadRange = true
                        if traveller == myTraveller {
                            // Overwrite lead with lead at table being shown
                            existing.lead = traveller.lead
                        }
                    }
                } else {
                    result.append(summary)
                }
            }
            return result
        }
        
        func reflectChange(board: BoardViewModel, traveller: TravellerViewModel, sitting: Seat) {
            state.sitting = sitting
            state.trickNumber = 0
            state.cardsPlayed = 0
            state.deal = Deal(cards: board.hand, playData: traveller.playData)
            state.contract = traveller.contract
            state.declarer = traveller.declarer
            state.lead = traveller.lead
            state.tricksMade = traveller.tricksMade
            state.constructTricks(playData: traveller.playData, declarer: traveller.declarer, trumps: traveller.contract.suit)
            state.havePlay = !state.tricks.isEmpty
        }
    }
}

struct PDFFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    var url: URL
    
    init(url: URL) {
        self.url = url
    }
    
    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }
    
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        try FileWrapper(url: url, options: .immediate)
    }
}
