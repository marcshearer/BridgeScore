//
//  Custom Button.swift
//  BridgeScore
//
//  Created by Marc Shearer on 14/12/2026.
//

import SwiftUI

struct CustomButton : View {
    @Environment(\.isEnabled) private var isEnabled
    var text: String
    var width: CGFloat = 130
    var height: CGFloat = 40
    var cornerRadius: CGFloat = 20
    var color: ThemeBackgroundColorName = .enabledButton
    var font: Font = inputTitleFont.bold(false)
    var action: ()->()
    
    var body : some View {
        Button {
            action()
        } label: {
            MiddleCentered {
                Text(text)
            }
            .frame(width: width, height: height)
            .font(font)
            .palette(isEnabled ? color : .disabledButton)
            .opacity(isEnabled ? 1 : 0.7)
            .cornerRadius(cornerRadius)
        }
        .focusable(false)
    }
}
