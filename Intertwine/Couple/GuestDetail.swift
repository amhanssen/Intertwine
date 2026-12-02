import SwiftUI

/// One guest: their invite link, replies and details (the website's guest page).
struct GuestDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let guestID: UUID
    @State private var name = ""
    @State private var party = 1
    @State private var loaded = false
    @State private var copied = false
    @State private var confirmingDelete = false
    @State private var card: InviteCardImage?

    var body: some View {
        Group {
            if let guest = store.data.guests.first(where: { $0.id == guestID }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.xl) {
                        ScreenHeader(title: guest.name, subtitle: "Party of \(guest.partySize)")
                        if store.data.remoteWeddingID != nil, let link = guest.inviteLink {
                            if store.isOnline(guest) { invite(guest, link) } else { notOnlineYet }
                        }
                        replies(guest)
                        details(guest)
                    }
                    .screenStyle()
                }
                .scrollDismissesKeyboard(.interactively)
                .refreshable { await store.sync() }
                .onAppear {
                    guard !loaded else { return }
                    loaded = true
                    name = guest.name
                    party = guest.partySize
                }
            } else {
                ContentUnavailableView("Guest removed", systemImage: "person.slash")
            }
        }
        .background(Palette.bgCanvas)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Their link would open "We couldn't find your invite", so it isn't offered yet.
    private var notOnlineYet: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Panel {
                Text("Invite link not ready")
                    .font(Typo.title3)
                    .foregroundStyle(Palette.textPrimary)
                Text("This guest is saved on your phone but hasn’t reached the website yet. Their link appears here once it works.")
                    .font(Typo.subheadline)
                    .foregroundStyle(Palette.textSecondary)
            }
            SyncProblemBanner()
        }
    }

    private func invite(_ guest: Guest, _ link: URL) -> some View {
        Panel {
            Text("Personal invite link")
                .font(Typo.title3)
                .foregroundStyle(Palette.textPrimary)
            Text("Send this to \(guest.name.components(separatedBy: " ").first ?? guest.name). It opens their invite: RSVPs, schedule, what to wear and your registry.")
                .font(Typo.subheadline)
                .foregroundStyle(Palette.textSecondary)
            Text(link.absoluteString)
                .font(Typo.footnote)
                .foregroundStyle(Palette.textSecondary)
                .textSelection(.enabled)
            ShareLink(item: link,
                      message: Text("Here’s your invite to \(store.wedding.coupleNames)’s wedding. RSVP and see every event here:")) {
                Text("Send invite")
            }
            .buttonStyle(.primary)
            if let card {
                ShareLink(item: card,
                          message: Text("Here’s your invite to \(store.wedding.coupleNames)’s wedding. RSVP and see every event here: \(link.absoluteString)"),
                          preview: SharePreview("Invite for \(guest.name)", image: Image(uiImage: card.image))) {
                    Label("Send invite card", systemImage: "sparkles")
                }
                .buttonStyle(.secondary)
                NavigationLink(value: HomePage.inviteDesign) {
                    Text("A picture of your invite in your \(InviteStyle(store.wedding.inviteStyle).name) design, with \(firstName(guest))’s link. ")
                        + Text("Change design").underline()
                }
                .font(Typo.footnote)
                .foregroundStyle(Palette.textSecondary)
                .buttonStyle(.plain)
            }
            Button(copied ? "Copied" : "Copy link") {
                UIPasteboard.general.url = link
                copied = true
            }
            .buttonStyle(.secondary)
            Link("See their invite", destination: link)
                .buttonStyle(.tertiary)
        }
        .task(id: "\(guest.name)|\(store.wedding.hashValue)") {
            card = InviteCardView.image(style: InviteStyle(store.wedding.inviteStyle), wedding: store.wedding,
                                        guestName: firstName(guest))
                .map { InviteCardImage(image: $0, name: "Invite for \(guest.name).png") }
        }
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }

    private func replies(_ guest: Guest) -> some View {
        let events = store.publishedEvents.filter(\.rsvpRequired)
        return VStack(alignment: .leading, spacing: Space.xs) {
            SectionTitle("Replies")
            if events.isEmpty {
                Text("Publish an event to start collecting replies.")
                    .font(Typo.subheadline)
                    .foregroundStyle(Palette.textSecondary)
            } else {
                RowGroup {
                    ForEach(events) { event in
                        if event.id != events.first?.id { RowDivider() }
                        NavigationLink(value: event.id) {
                            ReplyRow(title: event.name, reply: store.rsvp(for: event.id, guestID: guest.id))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func details(_ guest: Guest) -> some View {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return VStack(alignment: .leading, spacing: Space.md) {
            SectionTitle("Details")
            LabeledField(label: "Name", text: $name)
            PartyField(size: $party, max: 20)
            Button("Save changes") { store.saveGuest(guest.id, name: name, partySize: party) }
                .buttonStyle(.primary)
                .disabled(trimmed.isEmpty || (trimmed == guest.name && party == guest.partySize))
            Button("Remove guest", role: .destructive) { confirmingDelete = true }
                .buttonStyle(.tertiary)
                .confirmationDialog("Remove this guest?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                    Button("Remove", role: .destructive) {
                        dismiss()
                        store.deleteGuest(guestID)
                    }
                } message: {
                    Text("Their invite link stops working, and their replies are deleted.")
                }
        }
    }
}

struct PartyField: View {
    @Binding var size: Int
    var max = 10

    var body: some View {
        FieldBox(label: "How many people (including them)") {
            Stepper("\(size) \(Format.noun(size, "person", "people"))", value: $size, in: 1...max)
        }
    }
}

/// A guest or event with what was replied: Waiting, Coming · 2, or Can’t go.
struct ReplyRow: View {
    let title: String
    let reply: RSVP?

    var body: some View {
        HStack(spacing: Space.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Typo.headline)
                    .foregroundStyle(Palette.textPrimary)
                if let note = reply?.note, !note.isEmpty {
                    Text("“\(note)”")
                        .font(Typo.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            StatusBadge(kind: reply.map { $0.attending ? .coming($0.partyCount) : .declined } ?? .waiting)
        }
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

/// Checklist of people found in a contacts file. Nobody is ticked to start with, because the
/// file may hold everyone they know.
struct ImportGuestsSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let people: [PastedGuest]
    @State private var chosen: Set<PastedGuest> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    Text(people.isEmpty ? "No new names found in that file. Try “Paste a list” instead: copy the names and paste them in."
                         : "Tick the people you’re inviting.")
                        .font(Typo.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                    if !people.isEmpty {
                        Button(chosen.count == people.count ? "Clear all" : "Select all") {
                            chosen = chosen.count == people.count ? [] : Set(people)
                        }
                        .font(Typo.headline)
                        RowGroup {
                            ForEach(people, id: \.self) { person in
                                if person != people.first { RowDivider() }
                                row(person)
                            }
                        }
                    }
                }
                .screenStyle()
            }
            .background(Palette.bgCanvas)
            .navigationTitle("Import contacts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(chosen.isEmpty ? "Add" : "Add \(chosen.count)") {
                        store.addGuests(people.filter(chosen.contains))
                        dismiss()
                    }
                    .disabled(chosen.isEmpty)
                }
            }
        }
    }

    private func row(_ person: PastedGuest) -> some View {
        let on = chosen.contains(person)
        return Button {
            if on { chosen.remove(person) } else { chosen.insert(person) }
        } label: {
            HStack(spacing: 0) {
                ListRow(title: person.name, subtitle: person.party > 1 ? "Party of \(person.party)" : nil, showsChevron: false)
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(on ? Palette.iconPrimary : Palette.iconInactive)
                    .padding(.trailing, Space.md)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
