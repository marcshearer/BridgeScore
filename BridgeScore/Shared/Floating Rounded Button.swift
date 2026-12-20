//
//  Floating Rounded Button.swift
//  BridgeScore
//
//  Created by Marc Shearer on 20/12/2026.
//

import SwiftUI

struct FloatingRoundedButton : View {
    @Environment(\.isEnabled) private var isEnabled
    var attributedText: AttributedString? = nil
    var text: String? = nil
    var focusable: Bool = false
    var action: ()->()
    
    var body : some View {
        Button {
            action()
        } label: {
            MiddleCentered {
                Text(attributedText ?? AttributedString(text!))
            }
            .bold()
            .frame(width: 130, height: 40)
            .font(inputTitleFont)
            .palette(isEnabled ? .enabledButton : .disabledButton)
            .opacity(isEnabled ? 1 : 0.7)
            .cornerRadius(20)
        }
        .focusable(focusable)
        .focusEffectDisabled(!focusable)
    }
}
