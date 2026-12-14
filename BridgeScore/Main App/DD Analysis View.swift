//
//  DD Analysis View.swift
//  BridgeScore
//
//  Created by Marc Shearer on 14/12/2026.
//

import SwiftUI

struct DDAnalysisView : View {
    var completion: ()->()
    
    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                BiddingEditorButton(text: "Cancel") {
                    completion()
                }
                Spacer()
            }
            Spacer()
        }
    }
}
