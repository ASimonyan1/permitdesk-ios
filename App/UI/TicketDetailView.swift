import SwiftUI

@MainActor
struct TicketDetailView: View {
    @ObservedObject var store: TicketStore
    let original: Ticket

    private var ticket: Ticket {
        store.tickets.first { $0.id == original.id } ?? original
    }

    private var saved: Bool { store.favorites.contains(original.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if store.isStale || store.errorMessage != nil {
                    Label("Данные могут быть устаревшими", systemImage: "clock.arrow.circlepath")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        TicketCategoryIcon(category: ticket.category)
                        Text(ticket.category)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    Text(ticket.title)
                        .font(.title.bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("ticket.detail.title")
                    TicketStatusBadge(status: ticket.status)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Описание")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text(ticket.details)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    Divider().padding(.vertical, 4)
                    field("Район", value: ticket.district, icon: "mappin.and.ellipse")
                    field("Обновлено", value: ticket.updatedAt.formatted(
                        .dateTime.day().month(.wide).year().hour().minute().locale(Locale(identifier: "ru_RU"))
                    ), icon: "calendar")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(Color(uiColor: .secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                Button {
                    store.toggleFavorite(ticket.id)
                } label: {
                    Label(saved ? "Убрать из закладок" : "Добавить в закладки",
                          systemImage: saved ? "bookmark.fill" : "bookmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityLabel(Text(saved ? "Убрать из закладок" : "Добавить в закладки"))
                .accessibilityIdentifier("ticket.bookmark.toggle")
            }
            .padding(20)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(ticket.id)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func field(_ label: String, value: String, icon: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: icon)
                .frame(width: 20)
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.medium))
            }
        }
        .accessibilityElement(children: .combine)
    }
}
