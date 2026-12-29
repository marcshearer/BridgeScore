//
//  AI Analysis View.swift
//  BridgeScore
//
//  Created by Marc Shearer on 22/12/2026.
//

import SwiftUI

struct AIAnalysisView : View {
    @State var state: HandState
    @Binding var traveller: TravellerViewModel
    @Binding var playerName: String
    @State var cached: AIAnalysisViewModel? = nil
    @State var model: String = ""
    @State var perspective: AIPerspective
    @State var status: String = "Analysing..."
    var noTask: Bool = false
    var completion: ()->()
    
    @State var results: String? = nil
    let map: [String: [NSAttributedString.MarkdownAttributeType]] = ["**": [.bold],
                                                                     "@@": [.color]]
    
    var body: some View {
        VStack {
            let scorecard = Scorecard.current.scorecard!
            let scoreType = scorecard.type.boardScoreType
            let score = state.sitting.pair == .ns ? traveller.nsScore : scorecard.type.invertScore(score: traveller.nsScore)
            if let results = results {
                DDAnalysisWrapperView {
                    VStack {
                        Spacer().frame(height: 20)
                        HStack {
                            Spacer().frame(minWidth: 30, maxWidth: 50)
                            Image(systemName: "sparkles")
                            Spacer().frame(width: 10)
                            Text("AI Analysis")
                            Spacer()
                            Text("\(traveller.contract.compact)\(traveller.declarer.short) \(state.madeString)")
                            Spacer()
                            Text("\(scoreType.prefix(score: score))\(score.toString(places: min(1, scoreType.places)))\(scoreType.suffix)")
                            Spacer().frame(width: 50)
                        }
                        .font(defaultFont).bold()
                        .foregroundColor(Palette.handPlayer.contrastText)
                        Spacer().frame(height: 20)
                        HStack {
                            Spacer().frame(width: 40)
                            let attributedResults = AttributedString(NSAttributedString(markdown: results.replacing("♦", with: "@@♦@@").replacing("♥", with: "@@♥@@"), bigFont: boardFont, color: UIColor.red, map: map))
                            MaxHeightScrollLayout(maxHeight: 550) {
                                ScrollView {
                                    Text(attributedResults)
                                        //.frame(width: 520)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer().frame(width: 30)
                        }
                        Spacer().frame(height: 20)
                        HStack {
                            Spacer().frame(width: 5)
                            if let cached {
                                Text("Cached \(Utility.dateString(cached.date, format: "MMM YYYY"))")
                                Spacer()
                            }
                            TrailingText("\(cached?.clientId ?? Settings.current.currentAIClientId!.rawValue) \(model)")
                            Spacer().frame(width: 5)
                        }
                        .foregroundColor(Palette.handPlayer.contrastText)
                        .font(tinyFont)
                        Spacer().frame(height: 5)
                    }
                    .palette(.handTable)
                }
            } else {
                DDAnalysisWrapperView {
                    MiddleCenteredText(text: status)
                        .frame(width: 350, height: 100)
                        .font(defaultFont)
                }
                .frame(height: 300)
            }
            Spacer().frame(height: 50)
            Centered {
                FloatingRoundedButton(text: "Close") {
                    completion()
                }
            }
            Spacer()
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
        .task(id: traveller) {
            if !noTask {
                await (state, results, cached, model, status) = AIAnalysisView.updateState(state: state, traveller: traveller, perspective: perspective, playerName: playerName, sitting: state.sitting)
            }
        }
    }
    
    static func updateState(state: HandState, traveller: TravellerViewModel, perspective: AIPerspective, playerName: String, sitting: Seat, alwaysReturnCached: Bool = false) async -> (HandState, String?, AIAnalysisViewModel?, String, String) {
        var results: String? = nil
        var cached: AIAnalysisViewModel? = nil
        var model: String = ""
        var status: String = "Analysing..."
        
        state.aiPerspective = perspective
        do {
            state.updatingAI = true
            results = nil
            let playerName = (perspective == .wholeField ? "" : playerName)
            if let existing = Scorecard.current.aiAnalysis(boardIndex: traveller.boardIndex, perspective: perspective, playerName: playerName, model: Settings.current.currentAIModel), existing.instructVersion >= AIConfig.minimumInstructVersion {
                cached = existing
                results = existing.text
                state.updatingAI = false
                (_, model) = AIClient.shared.models.first(where: {$0.0 == existing.model}) ?? ("" , "")
            } else {
                cached = nil
                // Wait for state to settle down
                if AIClient.apiKey.trim() == "" {
                    status = "No API Key found!"
                } else {
                    try await Task.sleep(for: .milliseconds(500))
                    if let payload = await AIIntegration.shared.buildPayload(state: state, traveller: traveller, deal: state.deal, perspective: perspective, playerName: playerName, sitting: sitting) {
                        let partnershipSystem = getPartnershipSystem(traveller: traveller, playerName: playerName)
                        let (text, success) = try await AIIntegration.shared.analyseBoard(payload, perspective: perspective, partnershipSystem: partnershipSystem)
                        results = text
                        if success {
                            (_, model) = AIClient.shared.models.first(where: {$0.0 == Settings.current.currentAIModel}) ?? ("" , "")
                            if let existing = Scorecard.current.aiAnalysis(boardIndex: traveller.boardIndex, perspective: perspective, playerName: playerName, model: Settings.current.currentAIModel) {
                                existing.model = Settings.current.currentAIModel
                                existing.instructVersion = AIIntegration.shared.instructVersion
                                existing.text = text
                                existing.save()
                                if alwaysReturnCached {
                                    cached = existing
                                }
                            } else {
                                let new = AIAnalysisViewModel(scorecard: Scorecard.current.scorecard!, boardIndex: traveller.boardIndex, playerName: playerName, clientId: Settings.current.currentAIClientId.rawValue, model: Settings.current.currentAIModel, perspective: perspective, instructVersion: AIIntegration.shared.instructVersion, text: text)
                                new.insert()
                                if alwaysReturnCached {
                                    cached = new
                                }
                            }
                        } else {
                            fatalError("Unable to build payload")
                        }
                    }
                }
                state.updatingAI = false
            }
        } catch {
            // TODO Should probably trap this
            state.updatingAI = false
        }
        return (state, results, cached, model, status)
    }
    
    static func getPartnershipSystem(traveller: TravellerViewModel, playerName: String) -> PartnershipSystem? {
        var partnershipSystem: PartnershipSystem?
        
        if let scorecard = Scorecard.current.scorecard {
        
        // Only relevant if looking at myself or my partner
            if scorecard.scorer?.matches(name: playerName) ?? false || scorecard.partner?.matches(name: playerName) ?? false {
            
                // Try partner's partnership system first and then scorer's
                if let partner = scorecard.partner, let system = PartnershipSystem.read(player: partner) {
                    partnershipSystem = system
                } else if let scorer = scorecard.scorer, let system = PartnershipSystem.read(player: scorer) {
                    partnershipSystem = system
                }
            }
        }
        return partnershipSystem
    }
}

struct MaxHeightScrollLayout: Layout {
    var maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let idealSize = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(
            width: proposal.width ?? idealSize.width,
            height: min(idealSize.height, maxHeight)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
