//
//  Double Dummy.swift
//  BridgeScore
//
//  Created by Marc Shearer on 14/12/2026.
//

import DDSKit
import SwiftUI

@MainActor
final class DealAnalysis: ObservableObject {
    @Published var table: DoubleDummyTable?
    @Published var par: ParResult?
    @Published var errorMessage: String?

    private let solver = DoubleDummySolver()

    func analyseDeal(pbn: String, vulnerability: DDSVulnerability) async {
        do {
            let result = try await solver.solveAndCalculatePar(pbnDeal: pbn, vulnerability: vulnerability)
            print("2. Solved! Par:", result.par.scoreNS)
            self.table = result.table
            self.par = result.par
        } catch {
            print("3. Caught error:", error)
            self.errorMessage = error.localizedDescription
        }
    }
}
