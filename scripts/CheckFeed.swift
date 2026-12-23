import Foundation

@main
struct CheckFeed {
    static func main() throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let data = try Data(contentsOf: url)
        let rows = try JSONDecoder().decode([[String: String]].self, from: data)
        let clock = ISO8601DateFormatter()
        let tickets = try rows.reversed().map { try Ticket(fields: $0, clock: clock) }
            .sorted(by: Ticket.newestFirst)
        precondition(Set(tickets.map { $0.id }).count == tickets.count, "Duplicate ID")
        precondition(Set(tickets.map { $0.status }) == Set(TicketStatus.allCases), "Missing status")
        precondition(tickets.first?.id == "PD-1042", "UI tests expect PD-1042 at the top")
        precondition(tickets.allSatisfy { $0.matches("  ") })
        let first = tickets[0]
        precondition(first.matches("  фОнАрЬ ") && first.matches("освещение"))
        precondition(first.matches("центральный") && first.matches("школой"))
        precondition(tickets.filter { $0.matches("1042") } == [first])
        precondition(tickets.filter { $0.status == .progress && $0.matches("1042") }.isEmpty)
        precondition(tickets.first { $0.matches("яма") }?.id == "PD-1041")
        var invalid = rows[0]
        invalid["status"] = "unknown"
        do {
            _ = try Ticket(fields: invalid, clock: clock)
            fatalError("Unknown status accepted")
        } catch FeedError.malformed {}
        print("Verified \(tickets.count) tickets, search, ordering and invalid status rejection.")
    }
}
