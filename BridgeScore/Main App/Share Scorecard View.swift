//
//  Share Scorecard View.swift
//  BridgeScore
//
//  Created by Marc Shearer on 24/11/2023.
//

import UIKit
import SwiftUI
import MessageUI

enum ShareMethod: String, CaseIterable, Identifiable, RawRepresentable {
    var id: String { rawValue }
    
    case pdf = "PDF Format"
    case app = "Bridge Score Format"
}

struct MailAttachment: Identifiable {
    let id = UUID()
    let data: Data
    let mimeType: String
    let fileName: String
}

struct ShareScorecardView: View {
    var id = UUID()
    @Environment(\.presentationMode) var presentationMode: Binding<PresentationMode>
    @ObservedObject var scorecard: ScorecardViewModel
    @State var initialYOffset: CGFloat
    @State var yOffset: CGFloat = 0
    @State private var result: Result<MFMailComposeResult, Error>?
    @State private var players: [PlayerViewModel] = []
    @State private var playerIndex: Int = -1
    @State private var mailShowing = false
    @State private var toPlayer: PlayerViewModel! = nil
    @State private var includeComment = false
    @State private var includeResponsible = false
    @State var frame: CGRect?
    @State var dismissView: Bool = false
    @State var perspective: AIPerspective = .personal
    @State var playerName: String?
    @State var responsibleDisabled: Bool = true
    @State var firstTime: Bool = true
    var playerNames: [String] = []
    @State var shareMethod: ShareMethod = .pdf
    @State private var mailAttachment: MailAttachment?
    @State private var isExporting = false
    @State private var iteration = 0
    @State private var includeAllBoards = false
    @State private var includeBelow = 40
    let wholeFieldKey = "<wholeField>"
    
    init(scorecard: ScorecardViewModel, frame: CGRect? = nil, initialYOffset: CGFloat = 0) {
        self.scorecard = scorecard
        _frame = State(initialValue: frame)
        _initialYOffset = State(initialValue: initialYOffset)
        _yOffset = State(initialValue: initialYOffset)
        playerNames = getPlayerNames()
    }
    
    var body: some View {
        PopupStandardView("Detail", slideInId: id) {
            GeometryReader { geometry in
                VStack {
                    Banner(title: Binding.constant("Share Scorecard"), alternateStyle: true, back: true, backText: "Cancel", backAction: { dismissView
                        = true ; return false })
                    if MFMailComposeViewController.canSendMail() {
                        InsetView(title: "Recipient Details") {
                            VStack {
                                HStack {
                                    Spacer().frame(width: 14)
                                    if players.count > 0 {
                                        PickerInputSimple(title: "Send to", field: $playerIndex, values: players.map{$0.name}, topSpace: 20, width: 200, titleWidth: 206)
                                    }
                                    Spacer()
                                }
                                Spacer().frame(height: 10)
                                HStack {
                                    Spacer().frame(width: 14)
                                    VStack {
                                        LeadingText("Viewed as").frame(width: 200)
                                        Spacer()
                                    }
                                    .if(frame != nil) { view in
                                        view.frame(height: 150)
                                    }
                                    ScrollViewReader { proxy in
                                        ScrollView {
                                            VStack(spacing: 0) {
                                                ForEach(playerNames.indices, id: \.self) { index in
                                                    let playerName = playerNames[index]
                                                    VStack(spacing: 0) {
                                                        Spacer()
                                                        HStack {
                                                            Spacer().frame(width: 4)
                                                            Text(playerName == wholeFieldKey ? "Whole Field" : playerName)
                                                            Spacer()
                                                        }
                                                        Spacer()
                                                        Rectangle().frame(height: 1).foregroundColor(Palette.separator.background)
                                                    }
                                                    .id(playerName)
                                                    .frame(height: 36)
                                                    .if(playerName == self.playerName) { view in
                                                        view.palette(.alternate)
                                                    }
                                                    .contentShape(Rectangle())
                                                    .onTapGesture {
                                                        if playerName == wholeFieldKey {
                                                            perspective = .wholeField
                                                            shareMethod = .pdf
                                                            includeAllBoards = true
                                                        } else {
                                                            perspective = .personal
                                                            responsibleDisabled = (rotateTo == nil)
                                                            includeResponsible = (playerIndex == 0 || includeResponsible) && !responsibleDisabled
                                                        }
                                                        self.playerName = playerName
                                                    }
                                                }
                                            }
                                        }
                                        .onChange(of: playerName, initial: false) {
                                            proxy.scrollTo(playerName, anchor: (firstTime ? .center : nil))
                                            firstTime = false
                                        }
                                        .frame(width: 200)
                                        .if(frame != nil) { view in
                                            view.frame(height: 150)
                                        }
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(Palette.contrastTile.background, lineWidth: 1)
                                        )
                                    }
                                    Spacer()
                                }
                                Spacer().frame(height: 10)
                            }
                        }
                        InsetView(title: "Content") {
                            VStack(alignment: .leading) {
                                Spacer().frame(height: 30)
                                HStack(spacing: 0) {
                                    HStack(spacing: 0) {
                                        Text("Share in")
                                        Spacer()
                                    }
                                    .frame(width: 220)
                                    SegmentedPicker(options: ShareMethod.allCases, selection: $shareMethod, label: { method, selected  in
                                        Text(method.rawValue)
                                    })
                                    .frame(width: 400, height: 20)
                                    .disabled(perspective == .wholeField)
                                    Spacer()
                                }
                                .palette(.clear, perspective == .wholeField ? .faint : .normal)
                                Spacer().frame(height: 30)
                                HStack {
                                    Spacer().frame(width: 14)
                                    InputToggle(title: "Include all boards", field: $includeAllBoards, disabled: Binding.constant(false), topSpace: 15, width: 40, inlineTitleWidth: 200)
                                        .disabled(shareMethod != .pdf || perspective == .wholeField)
                                        .palette(.background, shareMethod != .pdf ? .faint : .normal)
                                    Spacer().frame(width: 20)
                                    HStack(spacing: 0) {
                                        InputInt(title: "Include below", field: $includeBelow, topSpace: 0, height: 40, width: 50, maxCharacters: 2, inlineTitleWidth: 120)
                                            .disabled(shareMethod != .pdf || includeAllBoards || perspective == .wholeField)
                                        Text(scorecard.type.boardScoreType.suffix)
                                    }
                                    .palette(.background, shareMethod != .pdf || includeAllBoards || perspective == .wholeField ? .faint : .normal)
                                    Spacer()
                                }
                                HStack {
                                    Spacer().frame(width: 14)
                                    InputToggle(title: "Include comments", field: $includeComment, disabled: Binding.constant(false), topSpace: 0, width: 40, inlineTitleWidth: 200)
                                        .disabled(shareMethod == .pdf || perspective == .wholeField)
                                        .palette(.background, shareMethod == .pdf || perspective == .wholeField ? .faint : .normal)
                                    Spacer()
                                }
                                HStack {
                                    Spacer().frame(width: 14)
                                    InputToggle(title: "Include responsible", field: $includeResponsible, disabled: $responsibleDisabled, topSpace: 10, width: 40, inlineTitleWidth: 200)
                                        .disabled(shareMethod == .pdf || perspective == .wholeField)
                                        .palette(.background, shareMethod == .pdf || perspective == .wholeField ? .faint : .normal)
                                    Spacer()
                                }
                                Spacer().frame(height: 20)
                            }
                        }
                        VStack {
                            if frame == nil {
                                Spacer()
                            } else {
                                Spacer().frame(height: 20)
                            }
                            Button {
                                let fileName = "\(scorecard.desc) \(scorecard.date.toString(format: "yyyy-MM-dd", localized: false))\(perspective == .wholeField ? " Commentary" : "")"
                                if shareMethod == .app {
                                    // Bridge Score App format
                                    if let playerName, let data = Export.export(scorecard: scorecard, playerName: playerName, includeComment: includeComment, includeResponsible: includeResponsible, rotateTo: rotateTo) {
                                        sendScorecardEmail(to: toPlayer?.email ?? "", subject: "Sharing \(fileName)", shareMethod: shareMethod, data: data, fileName: "\(fileName).bsjson", mimeType: "application/json")
                                    } else {
                                        MessageBox.shared.show("Error Exporting Scorecard")
                                    }
                                } else {
                                    // PDF Format
                                    MessageBox.shared.show("Preparing Document...\n\nThis can take several minutes", okText: nil, okAction: {
                                        Task {
                                            if let playerName, let url = await PDFExport.exportSessionPDF(filename: "\(fileName).pdf", perspective: perspective, playerName: playerName, includeAll: includeAllBoards, includeBelow: includeBelow) {
                                                sendScorecardEmail(to: toPlayer?.email ?? "", subject: "Sharing \(fileName)", shareMethod: shareMethod, fileURL: url, mimeType: "application/pdf")
                                            }
                                            MessageBox.shared.hide()
                                        }
                                    })
                                }
                            } label: {
                                VStack {
                                    Spacer()
                                    HStack {
                                        Spacer()
                                        Text("Send")
                                        Spacer()
                                    }
                                    Spacer()
                                }
                                .frame(width: 100, height: 40)
                                .font(.callout)
                                .palette(.enabledButton)
                                .cornerRadius(10)
                            }
                            Spacer()
                        }
                        .frame(height: 60)
                    } else {
                        Spacer()
                        HStack {
                            Spacer()
                            Text("Mail not supported")
                            Spacer()
                        }
                        Spacer()
                    }
                    Spacer()
                }
                .sheet(item: $mailAttachment) { attachment in
                    ScorecardMailView(scorecard: scorecard, toEmail: toPlayer?.email ?? "", fromEmail: MasterData.shared.scorer!.email, body: body(shareMethod: shareMethod, signature: true), attachment: attachment, mailShowing: $mailShowing, result: $result)
                }
                .background(Palette.alternate.background)
                .cornerRadius(10)
                .onAppear {
                    players = MasterData.shared.players.filter({(!$0.retired || $0 == scorecard.partner!) && $0.email != ""})
                    playerIndex = players.firstIndex(where: {$0.playerId == scorecard.scorer?.playerId}) ?? 0
                    if frame != nil {
                        withAnimation(.linear(duration: 0.25).delay(0.1)) {
                            yOffset = frame!.minY
                        }
                    }
                    includeBelow = (scorecard.type.boardScoreType == .percent ? 40 : 0)
                }
                .onChange(of: playerIndex, initial: false) { (from, to) in
                    updatePlayerName(from: from, to: to)
                }
                .onChange(of: mailShowing, initial: false) {
                    if !mailShowing {
                        if case .success(let reason) = result {
                            if reason == .cancelled {
                                // Allow retry
                            } else {
                                // Success - close
                                presentationMode.wrappedValue.dismiss()
                            }
                        } else {
                                // Error - report and close
                            MessageBox.shared.show("Error sending mail", okAction: {
                                presentationMode.wrappedValue.dismiss()
                            })
                        }
                    }
                }
                .offset(x: frame?.minX ?? 0, y: yOffset)
                .frame(width: (frame?.width ?? geometry.size.width), height: (frame?.height ?? geometry.size.height))
                .onChange(of: dismissView) {
                    if dismissView == true {
                        dismissView = false
                        withAnimation(.linear(duration: 0.25)) {
                            yOffset = initialYOffset
                        }
                        Utility.executeAfter(delay: 0.25) {
                            presentationMode.wrappedValue.dismiss()
                        }
                    }
                }
            }
        }
    }
    
    func sendScorecardEmail(to recipient: String, subject: String, shareMethod: ShareMethod, fileURL: URL? = nil, data: Data? = nil, fileName: String? = nil, mimeType: String) {
        var fileURL = fileURL
        if fileURL == nil {
            // If no file URL then data and filename will have been passed - write to temp file
            fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName!)
            do {
                try data!.write(to: fileURL!, options: .atomic)
            } catch {
                return
            }
        }
        
        #if targetEnvironment(macCatalyst)
        if let sharingClass = NSClassFromString("NSSharingService") as? NSObject.Type {
            mailShowing = true
            let selector = NSSelectorFromString("sharingServiceNamed:")
            if sharingClass.responds(to: selector),
               let unmanaged = sharingClass.perform(selector, with: "com.apple.share.Mail.compose" as NSString),
               let service = unmanaged.takeUnretainedValue() as? NSObject {
                service.setValue(recipient.isEmpty ? [] : [recipient], forKey: "recipients")
                service.setValue(subject, forKey: "subject")
                
                let performSelector = NSSelectorFromString("performWithItems:")
                if service.responds(to: performSelector) {
                    service.perform(performSelector, with: [body(shareMethod: shareMethod, signature: false), fileURL!])
                    result = .success(MFMailComposeResult.sent)
                    Utility.executeAfter(delay: 0.5) {
                        mailShowing = false
                    }
                    return
                }
            }
        }
        #endif
        
        // On iPad / iPhone (or fallback if Mail isn't configured on Mac):
        if let data = try? Data(contentsOf: fileURL!) {
            mailAttachment = MailAttachment(
                data: data,
                mimeType: mimeType,
                fileName: fileURL!.lastPathComponent
            )
        }
    }
    
    func body(shareMethod: ShareMethod, signature: Bool = true) -> String {
        var result = "<html><head/><body>"
        if perspective == .wholeField {
            result += "<p>Attached is a hand commentary for the \(scorecard.desc) event played in \(scorecard.location!.name) on \(Utility.dateString(scorecard.date, style: .full)).</p>"
        } else {
            result += "<p>Attached \(shareMethod == .app ? "is a copy" : "are details") of the \(scorecard.desc) event as played by \(scorecard.scorer!.name) and \(scorecard.partner!.name) in \(scorecard.location!.name) on \(Utility.dateString(scorecard.date, style: .full)).</p>"
        }
        if shareMethod == .app {
            result += "<p>Click on the attachment to import it into your Bridge Score history.</p>"
        }
        if signature {
            result += "<p>Regards,<br/>\(scorecard.scorer!.name)</p>"
        }
        result += "</body></html>"
        return result
    }
    
    func getPlayerNames() -> [String] {
        var scorer : PlayerViewModel? = nil
        var myNames: [String] = []
        // Add myself
        scorer = Scorecard.current.scorecard?.scorer
        if let scorer = scorer {
            myNames.append(scorer.name)
            // Add my teams names next
            if let myRanking = Scorecard.myRanking(session: 1) {
                for (index, seat) in Seat.paired.enumerated() {
                    if index < Scorecard.current.scorecard!.type.players {
                        if let player = myRanking.players[seat], player.uppercased() != scorer.name.uppercased() && player.uppercased() != scorer.bboName.uppercased() {
                            myNames.append(player)
                        }
                    }
                }
            }
        }
        
        // Now build other names
        let otherNames = Array(Set(Scorecard.current.rankingList.map({$0.players}).flatMap({$0.values}))).filter({!myNames.contains($0) && scorer?.name.uppercased() != $0.uppercased() && scorer?.bboName.uppercased() != $0.uppercased()}).sorted(by: {$0 < $1})
        
        return replaceBboNames(myNames) + [wholeFieldKey] + replaceBboNames(otherNames.sorted(by: {$0.uppercased() < $1.uppercased()}))
    }
    
    func replaceBboNames(_ names: [String]) -> [String] {
        var names = names
        if Scorecard.current.isImported && scorecard.importSource == .bbo {
            for index in names.indices {
                if let realName = MasterData.shared.realName(bboName: names[index]) {
                    names[index] = realName
                }
            }
        }
        return names
    }
    
    
    func updatePlayerName(from: Int, to: Int) {
        toPlayer = ((to >= 0 && to < players.count) ? players[to] : nil)
        if let toPlayer = toPlayer {
            if let playerName = playerNames.first(where: {$0.isEquivalent(to: toPlayer.name)}) {
                self.playerName = playerName
                responsibleDisabled = (rotateTo == nil)
                if responsibleDisabled {
                    includeResponsible = false
                }
            }
            if (to != 0 && from == 0) {
                includeComment = false
                includeResponsible = false
            } else if from != 0 && to == 0 {
                includeComment = true
                includeResponsible = !responsibleDisabled
            }
        }
    }
    
    var rotateTo: SeatPlayer? {
        var result: SeatPlayer? = nil
        if let playerName = playerName {
            let bboName = MasterData.shared.bboNames.first(where: {$0.name.isEquivalent(to: playerName)})?.bboName ?? ""
            if let ranking = Scorecard.current.rankings(player: (bboName: bboName, name: playerName)).first {
                var playerSeat: Seat?
                var mySeat: Seat?
                for seat in Seat.validCases {
                    if ranking.players[seat]?.isEquivalent(to: playerName) ?? false || ranking.players[seat]?.isEquivalent(to: bboName) ?? false {
                        playerSeat = seat
                    }
                    if ranking.players[seat]?.isEquivalent(to: scorecard.scorer!.name) ?? false || ranking.players[seat]?.isEquivalent(to: scorecard.scorer!.bboName) ?? false {
                        mySeat = seat
                    }
                }
                if let playerSeat = playerSeat, let mySeat = mySeat {
                    result = SeatPlayer(rawValue: mySeat.offset(to: playerSeat))
                }
            }
        }
        return result
    }
}

struct ScorecardMailView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    @State var scorecard: ScorecardViewModel
    @State var toEmail: String
    @State var fromEmail: String
    @State var body: String
    @State var attachment: MailAttachment
    @Binding var mailShowing: Bool
    @Binding var result: Result<MFMailComposeResult, Error>?

    class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let dismiss: DismissAction
        @Binding var mailShowing: Bool
        @Binding var scorecard: ScorecardViewModel
        @Binding var toEmail: String
        @Binding var result: Result<MFMailComposeResult, Error>?

        init(dismiss: DismissAction,
             mailShowing: Binding<Bool>,
             scorecard: Binding<ScorecardViewModel>,
             toEmail: Binding<String>,
             result: Binding<Result<MFMailComposeResult, Error>?>) {
            self.dismiss = dismiss
            _mailShowing = mailShowing
            _scorecard = scorecard
            _toEmail = toEmail
            _result = result
        }

        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult,
                                   error: Error?) {
            defer {
                mailShowing = false
                dismiss()
            }
            if let error = error {
                self.result = .failure(error)
            } else {
                self.result = .success(result)
                if result == .sent {
                    scorecard.sharedWith = toEmail
                    scorecard.saveScorecard()
                }
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        return Coordinator(dismiss: dismiss, mailShowing: $mailShowing, scorecard: $scorecard, toEmail: $toEmail,
                           result: $result)
    }

    func makeUIViewController(context: UIViewControllerRepresentableContext<ScorecardMailView>) -> MFMailComposeViewController {
        let mailViewController = MFMailComposeViewController()
        mailViewController.mailComposeDelegate = context.coordinator
        mailViewController.setPreferredSendingEmailAddress(fromEmail)
        mailViewController.setToRecipients([toEmail])
        mailViewController.setSubject("Sharing: \(scorecard.desc)")
        mailViewController.setMessageBody(body, isHTML: true)
        if !attachment.data.isEmpty {
            mailViewController.addAttachmentData(attachment.data, mimeType: attachment.mimeType, fileName: attachment.fileName)
        }
        mailShowing = true
        return mailViewController
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController,
                                context: UIViewControllerRepresentableContext<ScorecardMailView>) {

    }
}
