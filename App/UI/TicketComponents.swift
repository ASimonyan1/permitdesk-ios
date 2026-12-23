import SwiftUI

struct TicketCategoryIcon: View {
    let category: String
    @ScaledMetric(relativeTo: .body) private var size = 42.0

    private var symbol: (name: String, color: Color) {
        switch category {
        case "Освещение": return ("lightbulb.fill", .orange)
        case "Дороги": return ("car.fill", .indigo)
        case "Озеленение": return ("leaf.fill", .green)
        case "Уборка": return ("trash.fill", .teal)
        case "Благоустройство": return ("building.2.fill", .blue)
        default: return ("doc.text.fill", .secondary)
        }
    }

    var body: some View {
        Image(systemName: symbol.name)
            .font(.body.weight(.medium))
            .foregroundStyle(symbol.color)
            .frame(width: size, height: size)
            .background(symbol.color.opacity(0.13), in: RoundedRectangle(cornerRadius: 13))
            .accessibilityHidden(true)
    }
}

struct TicketStatusBadge: View {
    let status: TicketStatus

    private var presentation: (label: String, icon: String, color: Color) {
        switch status {
        case .open: return ("Новая", "circle.fill", .blue)
        case .progress: return ("В работе", "clock.fill", .indigo)
        case .done: return ("Решена", "checkmark.circle.fill", .green)
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: presentation.icon)
                .font(status == .open ? .caption2 : .caption)
                .foregroundStyle(presentation.color)
                .accessibilityHidden(true)
            Text(presentation.label)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(presentation.color.opacity(0.12), in: Capsule())
    }
}

struct TicketRow: View {
    let ticket: Ticket
    let bookmarked: Bool
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if !textSize.isAccessibilitySize {
                TicketCategoryIcon(category: ticket.category)
            }
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(ticket.category)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if bookmarked {
                        Image(systemName: "bookmark.fill")
                            .font(.caption)
                            .foregroundStyle(Color.accentColor)
                            .accessibilityLabel("В закладках")
                    }
                }
                Text(ticket.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(ticket.district)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ViewThatFits(in: .horizontal) {
                    HStack { metadata }.fixedSize()
                    VStack(alignment: .leading, spacing: 6) { metadata }
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var metadata: some View {
        TicketStatusBadge(status: ticket.status)
        Text(ticket.id)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
    }
}

struct TicketNotice: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .foregroundStyle(.secondary)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
                    .controlSize(.large)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}
