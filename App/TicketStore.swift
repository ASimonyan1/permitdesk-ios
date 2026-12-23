import Foundation
import Combine

@MainActor
final class TicketStore: ObservableObject {
    @Published private(set) var tickets: [Ticket] = []
    @Published private(set) var favorites: Set<String>
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var isStale = false

    private let source: () async throws -> Data
    private let seed: () throws -> Data
    private let defaults: UserDefaults
    private let parser = TicketParser()
    private var current = UUID()
    private let cacheKey = "tickets.validated.v1"
    private let bookmarkKey = "tickets.bookmarks.v1"

    init(defaults: UserDefaults = .standard,
         seed: @escaping () throws -> Data = Feed.sample,
         source: @escaping () async throws -> Data = { try await Feed.fetch() }) {
        self.defaults = defaults
        self.source = source
        self.seed = seed
        favorites = Set(defaults.stringArray(forKey: bookmarkKey) ?? [])
    }

    func toggleFavorite(_ id: String) {
        if !favorites.insert(id).inserted { favorites.remove(id) }
        defaults.set(favorites.sorted(), forKey: bookmarkKey)
    }

    func refresh() async {
        let request = UUID()
        current = request
        isLoading = true
        defer { if current == request { isLoading = false } }

        // A bundled snapshot makes first launch usable in airplane mode too.
        if tickets.isEmpty {
            let alternatives = [defaults.data(forKey: cacheKey), try? seed()]
            for data in alternatives.compactMap({ $0 }) {
                guard let restored = try? await parser.decode(data) else { continue }
                guard current == request, !Task.isCancelled else { return }
                tickets = restored
                isStale = true
                break
            }
        }
        do {
            try Task.checkCancellation()
            guard current == request else { return }
            let bytes = try await source()
            guard current == request else { return }
            try Task.checkCancellation()
            let snapshot = try await parser.decode(bytes)
            guard current == request, !Task.isCancelled else { return }
            // Only a fully validated response from the newest request may commit.
            defaults.set(bytes, forKey: cacheKey)
            tickets = snapshot
            isStale = false
            errorMessage = nil
        } catch {
            guard current == request, !Task.isCancelled else { return }
            isStale = !tickets.isEmpty
            errorMessage = (error as? FeedError)?.errorDescription ?? "Не удалось обновить заявки."
        }
    }
}
