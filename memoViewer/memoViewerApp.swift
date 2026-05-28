//
//  memoViewerApp.swift
//  memoViewer
//
//  Created by James Carlson on 5/27/26.
//

import SwiftUI

@main
struct memoViewerApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .frame(minWidth: 900, minHeight: 600)
        }
    }
}
