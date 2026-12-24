//
//  Menu Picker.swift
//  BridgeScore
//
//  Created by Marc Shearer on 24/12/2026.
//

import SwiftUI

struct MenuPicker : View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selected: String
    var options: [String]
    @State private var isPresented = false
    
    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            HStack {
                Text(selected)
                    .foregroundColor(.black)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isPresented, arrowEdge: .top) {
            MenuPickerPopover(selected: $selected, options: options, isPresented: $isPresented)
        }
    }
}

struct MenuPickerPopover: View {
    @Binding var selected: String
    var options: [String]
    @Binding var isPresented: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(options, id: \.self) { option in
                HStack {
                    Text("\(option)")
                    Spacer()
                    if selected == option {
                        Image(systemName: "checkmark")
                            .font(.body.weight(.semibold))
                    }
                }
                .frame(minWidth: 200)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.001))
                .contentShape(Rectangle())
                .onTapGesture {
                    selected = option
                    isPresented = false
                    dismissCatalystPopover()
                }
            }
        }
    }
    
    func dismissCatalystPopover() {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController?
            .presentedViewController?
            .dismiss(animated: true)
    }
}
