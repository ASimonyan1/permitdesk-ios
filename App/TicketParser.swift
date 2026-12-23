import Foundation

final class TicketParser {
    private let importer = PDImporter()

    func decode(_ data: Data) async throws -> [Ticket] {
        let rows: [[String: String]] = try await withCheckedThrowingContinuation { continuation in
            // The importer's cancellation contract suppresses callbacks. Always let
            // this small parse finish so the continuation resumes exactly once.
            _ = importer.parse(data: data) { records, error in
                if let records {
                    continuation.resume(returning: records)
                } else {
                    continuation.resume(throwing: error ?? FeedError.malformed)
                }
            }
        }
        let clock = ISO8601DateFormatter()
        return try rows.map { try Ticket(fields: $0, clock: clock) }.sorted(by: Ticket.newestFirst)
    }
}
