import Foundation

enum TicketStatus: String, CaseIterable, Hashable {
    case open, progress, done

    var label: String {
        switch self {
        case .open: return "Новые"
        case .progress: return "В работе"
        case .done: return "Решённые"
        }
    }
}

struct Ticket: Identifiable, Hashable {
    let id: String
    let title: String
    let district: String
    let status: TicketStatus
    let details: String
    let updatedAt: Date
    let category: String

    init(fields: [String: String], clock: ISO8601DateFormatter) throws {
        guard let id = fields["id"], let title = fields["title"],
              let district = fields["district"], let details = fields["details"],
              let category = fields["category"],
              let status = TicketStatus(rawValue: fields["status"] ?? ""),
              let date = clock.date(from: fields["updatedAt"] ?? "") else {
            throw FeedError.malformed
        }
        self.id = id
        self.title = title
        self.district = district
        self.status = status
        self.details = details
        self.updatedAt = date
        self.category = category
    }
}

enum FeedError: LocalizedError {
    case malformed
    case http(Int)
    case tooLarge

    var errorDescription: String? {
        switch self {
        case .malformed: return "Не удалось прочитать список заявок."
        case .http(let code): return "Сервер вернул код \(code)."
        case .tooLarge: return "Превышен размер списка заявок."
        }
    }
}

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
        return try rows.map { try Ticket(fields: $0, clock: clock) }.sorted {
            if $0.updatedAt == $1.updatedAt { return $0.id < $1.id }
            return $0.updatedAt > $1.updatedAt
        }
    }
}
