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

    func matches(_ text: String) -> Bool {
        let term = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty || [id, title, category, district, details].contains {
            $0.range(of: term, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    static func newestFirst(_ a: Ticket, _ b: Ticket) -> Bool {
        if a.updatedAt == b.updatedAt { return a.id < b.id }
        return a.updatedAt > b.updatedAt
    }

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
