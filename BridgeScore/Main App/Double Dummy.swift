//
//  Double Dummy.swift
//  BridgeScore
//
//  Created by Marc Shearer on 14/12/2026.
//

import DDSKit
import SwiftUI


struct DoubleDummyParContract {
    var contracts: [(declarers: [Seat], contract: Contract)] = []
    let score: Int
    
    mutating func addContract(declarers: [Seat] = [], contract: Contract) {
        contracts.append((declarers: declarers, contract: contract))
    }
}

@MainActor @Observable final class DealAnalysis {
    var table: [Suit:[AnyHashable : Int]] = [:]
    var par: [Pair:DoubleDummyParContract] = [:]
    var errorMessage: String?

    @ObservationIgnored let solver = DoubleDummySolver.shared

    // MARK: - Wrapper to analyse the deal and come up with double dummy table and par contract
    
    func analyseDeal(pbn: String, vulnerability: DDSVulnerability) async {
        do {
            let result = try await solver.solveAndCalculatePar(pbnDeal: pbn, vulnerability: vulnerability)
            let ddsTable = result.table
            self.setTable(ddsTable: ddsTable)
            self.par[.ns] = parseParContracts(contracts: result.par.contractsNS, score: result.par.scoreNS)
            self.par[.ew] = parseParContracts(contracts: result.par.contractsEW, score: result.par.scoreEW)
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }
    
    func setTable(ddsTable: DDSTable) {
        var mapped: [Suit:[Seat:Int]] = [:]
        for ddsStrain in DDSStrain.allCases {
            for ddsSeat in DDSSeat.allCases {
                let suit = Suit(dds: ddsStrain)
                let seat = Seat(dds: ddsSeat)
                mapped[suit, default: [:]][seat] = ddsTable.tricks[Int(ddsStrain.rawValue)][Int(ddsSeat.rawValue)]
            }
        }
        self.table = mapped
    }
    
    func parseParContracts(contracts: String, score: String) -> DoubleDummyParContract? {
        var parContract: DoubleDummyParContract?
        if let last = score.split(at: " ").last, let score = Int(last) {
            parContract = DoubleDummyParContract(score: score)
            let body: String = (contracts.split(separator: ":", maxSplits: 1).last.map(String.init) ?? contracts)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            
            let options = body.split(separator: ",")
            for option in options {
                if option.prefix(1).uppercased() == "P" {
                    parContract!.addContract(contract: Contract(level: .passout))
                } else {
                    
                    let parts = option.trimmingCharacters(in: .whitespaces).split(separator: " ")
                    if parts.count == 2 {
                        var declarers: [Seat] = []
                        let seat = Seat(string: parts[0].uppercased())
                        if seat != .unknown {
                            declarers.append(seat)
                        } else {
                            let pair = Pair(string: parts[0].uppercased())
                            if pair != .unknown {
                                declarers.append(contentsOf: pair.seats)
                            }
                        }
                        
                        if !declarers.isEmpty {
                            let suitWidth = parts[1].suffix(1).uppercased() == "X" ? 2 : 1
                            let suit = String(parts[1].suffix(suitWidth))
                            var levels = String(parts[1].dropLast(suitWidth))
                            for _ in 0..<levels.count {
                                let contract = Contract(string: (levels.prefix(1) + suit).uppercased())
                                levels = String(levels.dropFirst(1))
                                if contract.level != .blank {
                                    parContract!.addContract(declarers: declarers, contract: contract)
                                }
                            }
                        }
                    }
                }
            }
        }
        return parContract
    }
    
    // MARK: Wrapper to check a particular position for a particular contract
    
    func evaluatePosition(remainingDeal: Deal, contract: Contract, trickLeader: Seat, cardsOnTable: [Card], optimalOnly: Bool = true) async throws -> DoubleDummyPlayScores {
        var unpackedResult: DoubleDummyPlayScores
        if contract.suit != .blank {
            let result = try await solver.solveBoard(remainingPBN: remainingDeal.pbn, trump: contract.suit.dds, trickLeader: trickLeader.dds, currentTrick: cardsOnTable.map({$0.dds}), returnAllCards: !optimalOnly)
            unpackedResult = unpackSolveBoardResults(result)
        } else {
            unpackedResult = DoubleDummyPlayScores(tricksByCard: [:], bestTricks: nil)
        }
        return unpackedResult
    }
    
    func unpackSolveBoardResults(_ entries: [CardPlayResult]) -> DoubleDummyPlayScores {
            var tricksByCard: [Card: Int] = [:]
            var bestTricks: Int?

        for entry in entries where entry.score >= 0 || entry.score == -2 {
            let suit = Suit(dds: entry.suit)
            let card = Card(rank: Int(entry.rank) - 1, suit: suit)
            tricksByCard[card] = entry.score
            bestTricks = max(bestTricks ?? entry.score, entry.score)
            
            for equalRank in 2...14 where (entry.equalsMask & (1 << equalRank)) != 0 {
                let card = Card(rank: Int(equalRank) - 1, suit: suit)
                tricksByCard[card] = entry.score
            }
        }
        return DoubleDummyPlayScores(tricksByCard: tricksByCard, bestTricks: bestTricks)
    }
}

struct DoubleDummyPlayScores : Hashable {
    let tricksByCard: [Card: Int]
    let bestTricks: Int?

    func anyOptimal(preferHigh: Bool) -> Card? {
        var tricks = tricksByCard
        if let bestTricks {
            tricks = tricksByCard.filter({$0.value == bestTricks})
        }
        let cards = tricks.sorted(by: {$0.key.rank > $1.key.rank || ($0.key.rank == $1.key.rank && $0.key.suit > $1.key.suit)})
        let result = (preferHigh ? cards.first : cards.last)?.key
        return result
    }
    
    func isOptimal(_ card: Card) -> Bool {
        guard let bestTricks, let tricks = tricksByCard[card] else { return false }
        return tricks == bestTricks
    }
}
