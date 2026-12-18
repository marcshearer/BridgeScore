//
//  Segmented Picker.swift
//  BridgeScore
//
//  Created by Marc Shearer on 18/12/2026.
//

import SwiftUI

struct SegmentedPicker<Option: Hashable & Identifiable, LabelContent: View>: View {
    let options: [Option]
    @Binding var selection: Option
    @ViewBuilder let label: (Option, Bool) -> LabelContent

    @Namespace private var pillNamespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { option in
                let isSelected = selection == option

                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        selection = option
                    }
                } label: {
                    label(option, isSelected)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.accentColor)
                                    .matchedGeometryEffect(id: "activePill", in: pillNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 11))
    }
}
