import SwiftUI

enum CoupleTab: Hashable {
    case home, events, guests, registry, planning
}

/// Couple app — tabs: Home, Events, Guests, Registry, Planning.
struct CoupleTabView: View {
    @State private var tab: CoupleTab = .home

    var body: some View {
        TabView(selection: $tab) {
            CoupleHomeView(selectedTab: $tab)
                .modifier(AppTabBarStyle())
                .tabItem { Label("Home", systemImage: "house") }
                .tag(CoupleTab.home)
            EventsView()
                .modifier(AppTabBarStyle())
                .tabItem { Label("Events", systemImage: "calendar") }
                .tag(CoupleTab.events)
            GuestsView()
                .modifier(AppTabBarStyle())
                .tabItem { Label("Guests", systemImage: "person.2") }
                .tag(CoupleTab.guests)
            CoupleRegistryView()
                .modifier(AppTabBarStyle())
                .tabItem { Label("Registry", systemImage: "gift") }
                .tag(CoupleTab.registry)
            PlanningView()
                .modifier(AppTabBarStyle())
                .tabItem { Label("Planning", systemImage: "checklist") }
                .tag(CoupleTab.planning)
        }
    }
}

// MARK: - Home

struct CoupleHomeView: View {
    @Environment(AppStore.self) private var store
    @Binding var selectedTab: CoupleTab
    @State private var editing: WeddingEvent?
    @State private var confirmSignOut = false
    @State private var deletingAccount = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    header
                    SyncProblemBanner()
                    atAGlance
                    nextEvent
                    needsAttention
                    ThankYouSection()
                    OtherStoresSection()
                    more
                    Button("Preview as guest") { store.switchRole(to: .guest) }
                        .buttonStyle(.secondary)
                    account
                }
                .screenStyle()
            }
            .scrollDismissesKeyboard(.interactively)
            // Pull down to bring in new RSVPs and questions from the website.
            .refreshable { await store.sync() }
            .background(Palette.bgCanvas)
            .toolbar(.hidden, for: .navigationBar)
            .coupleDestinations()
            .fullScreenCover(item: $editing) { CreateEventFlow(event: $0) }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: Space.sm) {
            ScreenHeader(title: store.wedding.coupleNames,
                         eyebrow: ([Format.dayLong(store.wedding.date), store.wedding.venue]
                                   .filter { !$0.isEmpty }.joined(separator: " · ")))
            ProfileMenu()
        }
    }

    private var atAGlance: some View {
        VStack(spacing: Space.sm) {
            HeroCountdown()
            HStack(spacing: Space.sm) {
                Button { selectedTab = .guests } label: {
                    StatTile(value: "\(store.data.guests.count)",
                             label: "\(Format.noun(store.data.guests.count, "guest")) invited", large: true)
                }
                Button { selectedTab = .events } label: {
                    StatTile(value: "\(store.publishedReplies)",
                             label: "\(Format.noun(store.publishedReplies, "RSVP")) received", large: true)
                }
            }
            .buttonStyle(.plain)
            .frame(minHeight: 110)
        }
    }

    @ViewBuilder
    private var nextEvent: some View {
        let next = store.publishedEvents.first { event in
            event.day.map { Planning.daysUntil($0) >= 0 } ?? false
        }
        if let next, let day = next.day {
            VStack(alignment: .leading, spacing: Space.xs) {
                SectionTitle("Your next event")
                NavigationLink(value: next.id) {
                    VStack(alignment: .leading, spacing: 0) {
                        if let photo = next.coverPhoto {
                            PositionedPhoto(photo: photo, x: 50, y: 50)
                                .frame(height: 220)
                        }
                        VStack(alignment: .leading, spacing: Space.xxs) {
                            Text(countdown(Planning.daysUntil(day)))
                                .font(Typo.footnote)
                                .foregroundStyle(Palette.textSecondary)
                            Text(next.name)
                                .font(Typo.title2)
                                .foregroundStyle(Palette.textPrimary)
                            Text(Format.when(next))
                                .font(Typo.headline)
                                .foregroundStyle(Palette.textPrimary)
                            Text(Format.venue(next))
                                .font(Typo.subheadline)
                                .foregroundStyle(Palette.textSecondary)
                            Text(store.rsvpLine(next))
                                .font(Typo.subheadline)
                                .foregroundStyle(Palette.textSecondary)
                                .padding(.top, Space.xs)
                        }
                        .multilineTextAlignment(.leading)
                        .padding(Space.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .background(Palette.bgSurface)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(Palette.borderSubtle)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func countdown(_ days: Int) -> String {
        days == 0 ? "Today" : days == 1 ? "Tomorrow" : "In \(days) days"
    }

    /// One thing for the couple to do next.
    private struct Attention: Identifiable {
        enum Target { case event(UUID), questions, tab(CoupleTab), newEvent }
        let id: String
        let title: String
        let subtitle: String
        let target: Target
    }

    private var attention: [Attention] {
        var list = store.draftEvents.map { event in
            Attention(id: event.id.uuidString, title: "Finish \(event.name)",
                      subtitle: event.isComplete ? "Ready to publish" : "Missing \(event.missingDetails.joined(separator: ", "))",
                      target: .event(event.id))
        }
        let questions = store.unansweredQuestions.count
        if questions > 0 {
            list.append(Attention(id: "questions", title: "\(questions) guest \(Format.noun(questions, "question"))",
                                  subtitle: "Answer so guests don’t have to text you", target: .questions))
        }
        let soon = store.tasksDueSoon
        if !soon.isEmpty {
            list.append(Attention(id: "todos", title: "\(soon.count) \(Format.noun(soon.count, "to-do")) due soon",
                                  subtitle: soon.prefix(2).map(\.title).joined(separator: ", ") + (soon.count > 2 ? "…" : ""),
                                  target: .tab(.planning)))
        }
        if store.data.guests.isEmpty {
            list.append(Attention(id: "guests", title: "Add your guests",
                                  subtitle: "Each guest gets a personal invite link", target: .tab(.guests)))
        }
        if store.data.events.isEmpty {
            list.append(Attention(id: "events", title: "Add your first event",
                                  subtitle: "Welcome party, ceremony, brunch…", target: .newEvent))
        }
        return list
    }

    private var needsAttention: some View {
        let list = attention
        return VStack(alignment: .leading, spacing: Space.xs) {
            SectionTitle("Needs your attention")
            if list.isEmpty {
                Panel {
                    Text("You’re all caught up.")
                        .font(Typo.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                }
            } else {
                RowGroup {
                    ForEach(list) { item in
                        if item.id != list.first?.id { RowDivider() }
                        let row = ListRow(title: item.title, subtitle: item.subtitle)
                        switch item.target {
                        case .event(let id): NavigationLink(value: id) { row }
                        case .questions: NavigationLink(value: HomePage.questions) { row }
                        case .tab(let tab): Button { selectedTab = tab } label: { row }
                        case .newEvent: Button { editing = WeddingEvent() } label: { row }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var more: some View {
        let asked = store.data.questions.count
        return VStack(alignment: .leading, spacing: Space.xs) {
            SectionTitle("More")
            RowGroup {
                NavigationLink(value: HomePage.wedding) {
                    ListRow(title: "Wedding details", subtitle: "Names, date, travel and your photo", systemImage: "heart")
                }
                RowDivider()
                NavigationLink(value: HomePage.inviteDesign) {
                    ListRow(title: "Invite design",
                            subtitle: "\(InviteStyle(store.wedding.inviteStyle).name) · the look of your invites and invite card",
                            systemImage: "sparkles")
                }
                RowDivider()
                NavigationLink(value: HomePage.questions) {
                    ListRow(title: "Guest questions",
                            subtitle: asked == 0 ? "Nothing asked yet" : "\(asked) asked · \(store.unansweredQuestions.count) to answer",
                            systemImage: "bubble.left")
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var account: some View {
        if store.isSyncing, let email = store.signedInEmail {
            VStack(spacing: Space.xs) {
                Text("Signed in as \(email)")
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.textTertiary)
                Button("Sign out") { confirmSignOut = true }
                    .buttonStyle(.tertiary)
                Button("Delete account") { deletingAccount = true }
                    .buttonStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .sheet(isPresented: $deletingAccount) { DeleteAccountSheet() }
            .signOutDialog(isPresented: $confirmSignOut)
        }
    }
}

// MARK: - Events

struct EventsView: View {
    @Environment(AppStore.self) private var store
    @State private var editing: WeddingEvent?

    var body: some View {
        let count = store.data.events.count
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    ScreenHeader(title: "Events",
                                 subtitle: count == 0 ? "Every part of your wedding, in one place"
                                    : "\(count) \(Format.noun(count, "event")) · \(store.publishedEvents.count) published")
                    Button("Add an event") { editing = WeddingEvent() }
                        .buttonStyle(.primary)
                    if count == 0 {
                        Panel {
                            Text("No events yet. Add your welcome party, ceremony, brunch and anything else guests should know about.")
                                .font(Typo.subheadline)
                                .foregroundStyle(Palette.textSecondary)
                        }
                    }
                    VStack(spacing: Space.sm) {
                        ForEach(store.eventsByDate) { event in
                            NavigationLink(value: event.id) {
                                EventCard(title: event.name, date: Format.when(event), location: Format.venue(event),
                                          badge: event.status == .published ? .published : event.isComplete ? .draft : .needsInfo,
                                          trailing: footer(event), photo: event.coverPhoto)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .screenStyle()
            }
            .refreshable { await store.sync() }
            .background(Palette.bgCanvas)
            .toolbar(.hidden, for: .navigationBar)
            .coupleDestinations()
            .fullScreenCover(item: $editing) { CreateEventFlow(event: $0) }
        }
    }

    private func footer(_ event: WeddingEvent) -> String {
        let missing = event.missingDetails.count
        if event.status == .draft && missing > 0 { return "\(missing) \(Format.noun(missing, "detail")) missing" }
        return store.rsvpLine(event)
    }
}

// MARK: - Event detail (couple)

struct CoupleEventDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let eventID: UUID
    @State private var editing: WeddingEvent?
    @State private var confirmingUnpublish = false
    @State private var confirmingDelete = false

    var body: some View {
        Group {
            if let event = store.event(eventID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.xl) {
                        EventHeader(event: event)
                        status(event)
                        replies(event)
                        WherePanel(event: event)
                        DressCodePanel(event: event)
                        EventPlanningSection(eventID: event.id)
                        VStack(spacing: Space.xs) {
                            if event.status == .published {
                                Button("Hide from guests (back to draft)") { confirmingUnpublish = true }
                                    .buttonStyle(.tertiary)
                                    .confirmationDialog("Hide this event from guests?", isPresented: $confirmingUnpublish, titleVisibility: .visible) {
                                        Button("Hide from guests") { store.unpublish(eventID) }
                                    } message: {
                                        Text("Guests won’t see it until you publish it again. Their replies are kept.")
                                    }
                            }
                            Button("Delete event", role: .destructive) { confirmingDelete = true }
                                .buttonStyle(.tertiary)
                                .confirmationDialog("Delete this event?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                                    Button("Delete event", role: .destructive) {
                                        dismiss()
                                        store.deleteEvent(eventID)
                                    }
                                } message: {
                                    Text("Guests will no longer see it, and its RSVPs will be removed.")
                                }
                        }
                    }
                    .screenStyle()
                }
                .scrollDismissesKeyboard(.interactively)
                .refreshable { await store.sync() }
            } else {
                ContentUnavailableView("Event deleted", systemImage: "calendar.badge.exclamationmark")
            }
        }
        .background(Palette.bgCanvas)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $editing) { CreateEventFlow(event: $0) }
    }

    private func status(_ event: WeddingEvent) -> some View {
        VStack(spacing: Space.sm) {
            if event.status == .published {
                notice("Guests can see this event on their invite.", Palette.bgAccentSubtle, Palette.textPrimary)
            } else if event.isComplete {
                Button("Publish to guests") { store.publish(event) }
                    .buttonStyle(.primary)
            } else {
                notice("Add the \(event.missingDetails.joined(separator: ", ")) before guests can see this event.",
                       Palette.bgWarning, Palette.textWarning)
            }
            Button("Edit event") { editing = event }
                .buttonStyle(.secondary)
        }
    }

    private func notice(_ text: String, _ background: Color, _ color: Color) -> some View {
        Panel(background: background, bordered: false) {
            Text(text)
                .font(Typo.subheadline)
                .foregroundStyle(color)
        }
    }

    private func replies(_ event: WeddingEvent) -> some View {
        let guests = store.data.guests.sorted { $0.name < $1.name }
        return VStack(alignment: .leading, spacing: Space.xs) {
            SectionTitle("Replies")
            if !event.rsvpRequired {
                hint("Guests don’t need to reply to this event.")
            } else if guests.isEmpty {
                hint("Add guests to start collecting replies.")
            } else {
                hint(store.rsvpLine(event) + (event.rsvpDeadline.map { " · due \(Format.dayShort($0))" } ?? ""))
                RowGroup {
                    ForEach(guests) { guest in
                        if guest.id != guests.first?.id { RowDivider() }
                        NavigationLink(value: GuestRoute(id: guest.id)) {
                            ReplyRow(title: guest.name, reply: store.rsvp(for: event.id, guestID: guest.id))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(Typo.subheadline)
            .foregroundStyle(Palette.textSecondary)
    }
}
