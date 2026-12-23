import SwiftUI

@main
struct PermitDeskApp: App {
    @StateObject private var store: TicketStore

    @MainActor
    init() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-uiTesting") || NSClassFromString("XCTestCase") != nil {
            let suite = "dev.asimonyan.permitdesk.ui-tests"
            let defaults = UserDefaults(suiteName: suite)!
            defaults.removePersistentDomain(forName: suite)
            _store = StateObject(wrappedValue: TicketStore(defaults: defaults, source: { try Feed.sample() }))
        } else {
            _store = StateObject(wrappedValue: TicketStore())
        }
    }

    var body: some Scene {
        WindowGroup {
            TicketListView(store: store)
                .task { await store.refresh() }
        }
    }
}
