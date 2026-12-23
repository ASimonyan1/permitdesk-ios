import XCTest
@testable import PermitDesk

final class TicketStoreTests: XCTestCase {
    private func isolatedDefaults() -> UserDefaults {
        let suite = "test." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    @MainActor
    func testInvalidResponseKeepsLastGoodSnapshotAndBookmarkAcrossLaunches() async throws {
        let defaults = isolatedDefaults()
        let bytes = try Feed.sample()
        let first = TicketStore(defaults: defaults, source: { bytes })
        await first.refresh()
        XCTAssertNil(first.errorMessage)
        XCTAssertFalse(first.isStale)
        let item = try XCTUnwrap(first.tickets.first)
        first.toggleFavorite(item.id)

        let broken = TicketStore(defaults: defaults, seed: { Data("[]".utf8) },
                                 source: { Data("[{}]".utf8) })
        await broken.refresh()
        XCTAssertTrue(broken.isStale)
        XCTAssertNotNil(broken.errorMessage)
        XCTAssertEqual(broken.tickets, first.tickets)
        XCTAssertEqual(broken.favorites, [item.id])

        let offline = TicketStore(defaults: defaults, seed: { Data("[]".utf8) },
                                  source: { throw URLError(.notConnectedToInternet) })
        await offline.refresh()
        XCTAssertEqual(offline.tickets, first.tickets)
        XCTAssertFalse(offline.isLoading)
    }

    @MainActor
    func testEarlierResponseCannotReplaceNewerListOrCache() async throws {
        let defaults = isolatedDefaults()
        let bytes = try Feed.sample()
        let started = expectation(description: "First request is in flight")
        var suspended: CheckedContinuation<Data, Never>?
        var calls = 0
        let store = TicketStore(defaults: defaults, source: {
            calls += 1
            if calls == 1 {
                return await withCheckedContinuation { pending in
                    suspended = pending
                    started.fulfill()
                }
            }
            return bytes
        })
        let old = Task { await store.refresh() }
        await fulfillment(of: [started], timeout: 5)
        await store.refresh()
        suspended?.resume(returning: Data("[]".utf8))
        await old.value
        XCTAssertFalse(store.tickets.isEmpty)
        XCTAssertNil(store.errorMessage)
        XCTAssertFalse(store.isLoading)
        let next = TicketStore(defaults: defaults, seed: { Data("[]".utf8) },
                               source: { throw FeedError.http(503) })
        await next.refresh()
        XCTAssertEqual(next.tickets, store.tickets)
    }

    @MainActor
    func testFirstLaunchWithoutConnectionShowsSample() async {
        let store = TicketStore(defaults: isolatedDefaults(), source: { throw FeedError.http(503) })
        await store.refresh()
        XCTAssertEqual(store.tickets.first?.id, "PD-1042")
        XCTAssertTrue(store.isStale)
        XCTAssertNotNil(store.errorMessage)
    }

    @MainActor
    func testValidEmptyArrayClearsThePreviousSnapshot() async {
        let store = TicketStore(defaults: isolatedDefaults(), source: { Data("[]".utf8) })
        await store.refresh()
        XCTAssertTrue(store.tickets.isEmpty)
        XCTAssertFalse(store.isStale)
        XCTAssertNil(store.errorMessage)
    }
}
