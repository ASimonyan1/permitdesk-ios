import SwiftUI

@MainActor
struct TicketListView: View {
    @ObservedObject var store: TicketStore

    var body: some View {
        TabView {
            TicketBrowser(store: store, bookmarksOnly: false)
                .tabItem { Label("Заявки", systemImage: "list.bullet.rectangle") }
            TicketBrowser(store: store, bookmarksOnly: true)
                .tabItem { Label("Закладки", systemImage: "bookmark") }
        }
    }
}

@MainActor
private struct TicketBrowser: View {
    @ObservedObject var store: TicketStore
    let bookmarksOnly: Bool
    @State private var query = ""
    @State private var status: TicketStatus?

    private var source: [Ticket] {
        bookmarksOnly ? store.tickets.filter { store.favorites.contains($0.id) } : store.tickets
    }

    private var matches: [Ticket] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return source }
        return source.filter { ticket in
            [ticket.id, ticket.title, ticket.category, ticket.district, ticket.details]
                .contains { $0.localizedStandardContains(term) }
        }
    }

    private var results: [Ticket] {
        guard let status else { return matches }
        return matches.filter { $0.status == status }
    }

    private var emptyNotice: TicketNotice {
        if store.tickets.isEmpty, let error = store.errorMessage {
            return TicketNotice(
                symbol: "exclamationmark.triangle",
                title: "Не удалось загрузить заявки",
                message: error,
                actionTitle: "Повторить",
                action: { Task { await store.refresh() } }
            )
        }
        if source.isEmpty && bookmarksOnly {
            return TicketNotice(
                symbol: "bookmark",
                title: "Здесь будут ваши закладки",
                message: "Откройте заявку и нажмите «Добавить в закладки»."
            )
        }
        if source.isEmpty {
            return TicketNotice(
                symbol: "tray",
                title: "Заявок пока нет",
                message: "Потяните список вниз, чтобы обновить его."
            )
        }
        return TicketNotice(
            symbol: "magnifyingglass",
            title: "Ничего не найдено",
            message: "Измените запрос или выберите другой статус.",
            actionTitle: "Сбросить фильтры",
            action: {
                query = ""
                status = nil
            }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                if !store.tickets.isEmpty && (store.isStale || store.errorMessage != nil) {
                    Section {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Данные могут быть устаревшими").font(.subheadline.bold())
                                Text(store.errorMessage ?? "Показана последняя сохранённая версия.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "clock.arrow.circlepath").foregroundStyle(.orange)
                        }
                        .padding(.vertical, 4)
                    }
                }

                if !source.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            filter(nil, count: matches.count)
                            ForEach(TicketStatus.allCases, id: \.self) { choice in
                                filter(choice, count: matches.filter { $0.status == choice }.count)
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                if store.tickets.isEmpty && store.isLoading {
                    ProgressView("Загружаем заявки…")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                        .listRowBackground(Color.clear)
                } else if results.isEmpty {
                    emptyNotice.listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(results) { ticket in
                            let saved = store.favorites.contains(ticket.id)
                            NavigationLink(value: ticket) {
                                TicketRow(ticket: ticket, bookmarked: saved)
                            }
                            .accessibilityIdentifier((bookmarksOnly ? "bookmark." : "ticket.") + ticket.id)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button {
                                    store.toggleFavorite(ticket.id)
                                } label: {
                                    Label(saved ? "Убрать" : "Сохранить",
                                          systemImage: saved ? "bookmark.slash" : "bookmark")
                                }
                                .tint(saved ? Color.orange : Color.accentColor)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(bookmarksOnly ? "Закладки" : "Заявки")
            .navigationDestination(for: Ticket.self) { ticket in
                TicketDetailView(store: store, original: ticket)
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Номер, район или тема")
            .refreshable { await store.refresh() }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if store.isLoading {
                        ProgressView().accessibilityLabel("Обновление")
                    } else {
                        Button {
                            Task { await store.refresh() }
                        } label: {
                            Label("Обновить заявки", systemImage: "arrow.clockwise")
                        }
                        .accessibilityIdentifier("ticket.refresh")
                    }
                }
            }
        }
    }

    private func filter(_ choice: TicketStatus?, count: Int) -> some View {
        let selected = choice == status
        let title = choice?.label ?? "Все"
        return Button {
            status = choice
        } label: {
            HStack(spacing: 5) {
                Text(title)
                Text(String(count)).monospacedDigit().opacity(0.8)
            }
            .font(.subheadline.weight(.medium))
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(selected ? Color.accentColor : Color(uiColor: .secondarySystemGroupedBackground),
                        in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text("Заявок: \(count)"))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("status." + (choice?.rawValue ?? "all"))
    }
}
