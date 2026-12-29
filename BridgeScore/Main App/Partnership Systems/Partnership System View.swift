//
//  BiddingPlayView.swift
//  BridgeScore
//
//  Created by Marc Shearer on 29/12/2026.
//

import SwiftUI

struct PartnershipSystemView: View {
    @Binding var system: PartnershipSystem
    
    private let majorOptions = ["4-card majors", "5-card majors"]
    private let oneNTOptions = ["12-14", "14-16", "15-17", "12-14 NV / 15-17 Vul"]
    private let attitudeOptions = ["Reverse (low encourages)", "Standard (high encourages)", "Upside-Down (low encourages)"]
    private let countOptions = ["Standard (high-low = even)", "Reverse (low-high = even)", "Upside-Down (low-high = even)"]
    private let discardOptions = ["McKenney", "Odd Encourage - Even McKenney", "Reverse Attitude", "Standard Attitude"]
    
    var body: some View {
        VStack(spacing: 0) {
            Banner(title: Binding.constant("Partnership System"), alternateStyle: true, alternateColor: true, height: 80, bottomSpace: false, backForceDismiss: true, leftTitle: true)
            Form {
                Section("Quick Presets") {
                    HStack(spacing: 12) {
                        Button("Standard Acol") { system = .standardAcol }
                        Button("Benji Acol") { system = .benjiAcol }
                        Button("5-card Majors") { system = .fiveCardMajors }
                    }
                    .buttonStyle(.bordered)
                }
                
                Section("General & Notrump") {
                    TextField("Base System", text: $system.baseSystem)
                    Picker("Major Length", selection: $system.majorLength) {
                        ForEach(majorOptions, id: \.self) { Text($0) }
                    }
                    Picker("1NT ", selection: $system.oneNT) {
                        ForEach(oneNTOptions, id: \.self) { Text($0) }
                    }
                    TextField("2NT Range", text: $system.twoNT)
                }
                
                Section("Two-Level Openings") {
                    TextField("2♣ Opening", text: $system.twoClubs)
                    TextField("2♦ Opening", text: $system.twoDiamonds)
                    TextField("2♥ Opening", text: $system.twoHearts)
                    TextField("2♠ Opening", text: $system.twoSpades)
                }
                
                Section("Conventions") {
                    TextField("Key Conventions", text: $system.conventions, axis: .vertical)
                        .lineLimit(2...4)
                }
                
                Section("Defensive Leads & Carding") {
                    TextField("Leads vs NT", text: $system.leadsVsNT)
                    TextField("Leads vs Suit", text: $system.leadsVsSuit)
                    Picker("Attitude Signals", selection: $system.attitudeSignal) {
                        ForEach(attitudeOptions, id: \.self) { Text($0) }
                    }
                    Picker("Count Signals", selection: $system.countSignal) {
                        ForEach(countOptions, id: \.self) { Text($0) }
                    }
                    Picker("Discards", selection: $system.discards) {
                        ForEach(discardOptions, id: \.self) { Text($0) }
                    }
                }
                
                Section("Extra Partnership Notes") {
                    TextField("e.g. Lebensohl over weak 2s, Landy over 1NT...", text: $system.extraNotes, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .formStyle(.grouped)
        }
    }
}
