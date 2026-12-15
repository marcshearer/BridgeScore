//
//  Double Dummy.swift
//  BridgeScore
//
//  Created by Marc Shearer on 14/12/2026.
//

import DDSKit
import SwiftUI


@MainActor @Observable final class DealAnalysis {
    var table: [Suit:[Seat: Int]] = [:]
    var par: ParResult?
    var errorMessage: String?

    @ObservationIgnored let solver = DoubleDummySolver()

    func analyseDeal(pbn: String, vulnerability: DDSVulnerability) async {
        do {
            let result = try await solver.solveAndCalculatePar(pbnDeal: pbn, vulnerability: vulnerability)
            let ddsTable = result.table
            self.setTable(ddsTable: ddsTable)
            self.par = result.par
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }
    
    func setTable(ddsTable: DDSTable) {
        var mapped: [Suit:[Seat:Int]] = [:]
        for ddsStrain in 0...4 {
            for ddsSeat in 0...3 {
                let suit = Suit(dds: ddsStrain)
                let seat = Seat(dds: ddsSeat)
                mapped[suit, default: [:]][seat] = ddsTable.tricks[ddsStrain][ddsSeat]
            }
        }
        self.table = mapped
    }
}
