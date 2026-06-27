import SwiftUI

@main
struct TokenMeterApp: App {
    @StateObject private var store = UsageStore()

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(store)
                .onAppear { Task { await store.refresh() } }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "gauge.with.dots.needle.33percent")
                Text(Formatters.compact(store.totalTokens))
            }
        }
        .menuBarExtraStyle(.window)
    }
}
