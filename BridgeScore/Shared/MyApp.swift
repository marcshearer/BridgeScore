//
//  MyApp.swift
//  BridgeScore
//
//  Created by Marc Shearer on 25/02/2021.
//

import CloudKit
import CoreData
import SwiftUI
#if !widget
    import DDSKit
#endif

class MyApp {
    
    
    enum Target {
        case iOS
        case macOS
    }
   
    enum Format {
        case computer
        case tablet
        case phone
    }

    enum Database: String {
        case development = "Development"
        case production = "Production"
        case unknown = ""
        
        public var name: String {
            return self.rawValue
        }
    }
    
    public static let cloudContainer = CKContainer.init(identifier: iCloudIdentifier)
    public static let publicDatabase = cloudContainer.publicCloudDatabase
    public static let privateDatabase = cloudContainer.privateCloudDatabase
    
    #if !widget
    static let databaseTables: [NSEntityDescription] = [
        ScorecardMO.entity(),
        BoardMO.entity(),
        TableMO.entity(),
        LayoutMO.entity(),
        PlayerMO.entity(),
        LocationMO.entity(),
        RankingMO.entity(),
        RankingTableMO.entity(),
        TravellerMO.entity(),
        BBONameMO.entity(),
        OverrideMO.entity(),
        DoubleDummyMO.entity(),
        BoardSummaryMO.entity(),
        AIAnalysisMO.entity()]
    #endif
    
    static let shared = MyApp()
    
    static let defaults = UserDefaults(suiteName: appGroup)!
    
    /// Database to use - This  **MUST MUST MUST** match icloud entitlement
    static let expectedDatabase: Database = .production
    
    public static var database: Database = .unknown
    public static var undoManager = UndoManager()
    
    #if targetEnvironment(macCatalyst)
        public static let target: Target = .macOS
        public static let format: Format = .computer
    #else
        public static let target: Target = .iOS
        public static var format: Format = UIDevice.current.userInterfaceIdiom == .phone ? .phone : .tablet
    #endif

    public func start() {
        #if !widget
            MasterData.shared.load()
        #endif
        Themes.selectTheme(.standard)
        self.registerDefaults()
        #if !widget
            Version.current.load()
        
            // Remove comment (CAREFULLY) if you want to clear the iCloud DB
            // DatabaseUtilities.initialiseAllCloud() {
            // Remove (CAREFULLY) if you want to clear the Core Data DB
            // And always set a trap on this line
            // DatabaseUtilities.initialiseAllCoreData()
        
            self.setupDatabase()
        
            Task {
                if MyApp.target == .macOS {
                    await DoubleDummySolver.shared.configure(maxMemoryMB: 600, maxThreads: 4)
                } else {
                    await DoubleDummySolver.shared.configure(maxMemoryMB: 400, maxThreads: 2)
                }
            }
        
            // self.setupPreviewData()
            //}
                  
            #if canImport(UIKit)
                UITextView.appearance().backgroundColor = .clear
                UITextView.appearance().borderStyle = .none
                UITextField.appearance().backgroundColor = .clear
                UISegmentedControl.appearance().selectedSegmentTintColor = UIColor(Palette.tile.background)
            #endif
        #endif
    }
    
    private func setupDatabase() {
        
        // Get saved database
        MyApp.database = Database(rawValue: UserDefault.database.string) ?? .unknown
        
            // Check which database we are connected to
    }
     
    private func setupPreviewData() {
        let viewContext = CoreData.context!
        
        do {
            try viewContext.save()
        } catch {
            fatalError()
        }
    }
    
    private func registerDefaults() {
        var initial: [String:Any] = [:]
        for value in UserDefault.allCases {
            initial[value.name] = value.defaultValue ?? ""
        }

        for type in FilterType.allCases {
            for value in FilterUserDefault.allCases {
                initial[value.name(type)] = value.defaultValue ?? ""
            }
            MyApp.defaults.register(defaults: initial)
        }

        MyApp.defaults.register(defaults: initial)
    }
}

enum BridgeScoreError: Error {
    case invalidData
}
