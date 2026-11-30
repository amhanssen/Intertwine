import SwiftUI

// MARK: - Guests (couple)

struct GuestsView: View {
    @Environment(AppStore.self) private var store
    @State private var addingGuest = false
    @State private var pickingContacts = false
    @State private var pasting = false
    @State private var editing: Guest?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    ScreenHeader(title: "Guests",
                                 subtitle: "\(store.data.guests.count) \(store.data.guests.count == 1 ? "invitation" : "invitations") · \(store.totalInvitedPeople) \(store.totalInvitedPeople == 1 ? "person" : "people")")

                    if !store.unansweredQuestions.isEmpty {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            SectionTitle("Questions from guests")
                            ForEach(store.unansweredQuestions) { question in
                                QuestionAnswerCard(question: question)
                            }
                        }
                    }

                    if !store.publishedEvents.isEmpty {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            SectionTitle("RSVPs by event")
                            RowGroup {
                                ForEach(Array(store.publishedEvents.enumerated()), id: \.element.id) { index, event in
                                    if index > 0 { RowDivider() }
                                    let counts = store.rsvpCounts(for: event)
                                    NavigationLink(value: event.id) {
                                        ListRow(title: event.name,
                                                subtitle: "\(counts.attending) attending · \(counts.declined) can’t go · \(counts.pending) waiting",
                                                systemImage: "calendar")
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: Space.xs) {
                        HStack {
                            SectionTitle("Guest list")
                            Menu {
                                Button("Pick from Contacts", systemImage: "person.crop.circle.badge.plus") {
                                    pickingContacts = true
                                }
                                Button("Paste a list", systemImage: "doc.on.clipboard") { pasting = true }
                                Button("Add one guest", systemImage: "plus") { addingGuest = true }
                            } label: {
                                Label("Add guests", systemImage: "plus")
                                    .font(Typo.headline)
                            }
                            .fixedSize()
                        }
                        if store.isSyncing && !store.data.guests.isEmpty {
                            Text("Tap \(Image(systemName: "square.and.arrow.up")) to send or copy a guest’s personal link to the wedding website.")
                                .font(Typo.footnote)
                                .foregroundStyle(Palette.textTertiary)
                        }
                        RowGroup {
                            ForEach(Array(store.data.guests.enumerated()), id: \.element.id) { index, guest in
                                if index > 0 { RowDivider() }
                                HStack(spacing: 0) {
                                    Button { editing = guest } label: {
                                        ListRow(title: guest.name,
                                                subtitle: guest.partySize == 1 ? "Invitation for 1" : "Invitation for \(guest.partySize)",
                                                showsChevron: !store.isSyncing)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityHint("Edit this guest")
                                    if store.isSyncing, let link = guest.inviteLink {
                                        InviteLinkButton(guest: guest, link: link)
                                            .padding(.trailing, Space.xs)
                                    }
                                }
                            }
                        }
                    }
                }
                .screenStyle()
            }
            .refreshable { await store.sync() }
            .background(Palette.bgCanvas)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { CoupleEventDetailView(eventID: $0) }
            .sheet(isPresented: $pasting) { PasteGuestsSheet() }
            .sheet(item: $editing) { EditGuestSheet(guest: $0) }
            .sheet(isPresented: $addingGuest) { AddGuestSheet() }
            .background { ContactPicker(isPresented: $pickingContacts) { store.addGuests(named: $0) } }
        }
    }
}

/// Sends or copies a guest's personal website link. "Copy link" is separate because the
/// share sheet's Copy only copies the message, not the link.
private struct InviteLinkButton: View {
    @Environment(AppStore.self) private var store
    let guest: Guest
    let link: URL
    @State private var copied = false

    var body: some View {
        Menu {
            ShareLink(item: link,
                      message: Text("Here’s your invite to \(store.wedding.coupleNames)’s wedding. RSVP and see every event here:")) {
                Label("Send invite", systemImage: "square.and.arrow.up")
            }
            Button("Copy link", systemImage: "doc.on.doc") {
                UIPasteboard.general.url = link
                copied = true
            }
        } label: {
            Image(systemName: copied ? "checkmark" : "square.and.arrow.up")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Palette.iconPrimary)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Send \(guest.name) their invite link")
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }
}

/// A guest's question with a reply box. Answers show up for the guest under Details.
struct QuestionAnswerCard: View {
    @Environment(AppStore.self) private var store
    let question: GuestQuestion
    @State private var reply = ""

    var body: some View {
        Panel {
            Text(store.guestName(question.guestID) + aboutText)
                .font(Typo.footnote)
                .foregroundStyle(Palette.textSecondary)
            Text(question.text)
                .font(Typo.body)
                .foregroundStyle(Palette.textPrimary)
            HStack(spacing: Space.xs) {
                TextField("Write a reply", text: $reply, axis: .vertical)
                    .font(Typo.body)
                    .padding(.horizontal, Space.sm)
                    .padding(.vertical, Space.xs)
                    .background(Palette.bgSunken, in: RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                Button("Send") {
                    store.answer(question.id, with: reply)
                    reply = ""
                }
                .font(Typo.headline)
                .disabled(reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var aboutText: String {
        guard let id = question.eventID, let event = store.event(id) else { return " asked" }
        return " asked about the \(event.name)"
    }
}

struct AddGuestSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var partySize = 1

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Space.lg) {
                LabeledField(label: "Name", text: $name, placeholder: "e.g. Jessica Avery")
                FieldBox(label: "Invitation covers") {
                    Stepper(partySize == 1 ? "1 person" : "\(partySize) people", value: $partySize, in: 1...8)
                }
                Spacer()
            }
            .screenStyle()
            .background(Palette.bgCanvas)
            .navigationTitle("Add guest")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        store.addGuest(named: name, partySize: partySize)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Changes a guest's name or party size, or removes them.
struct EditGuestSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var guest: Guest
    @State private var confirmingDelete = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Space.lg) {
                LabeledField(label: "Name", text: $guest.name)
                FieldBox(label: "Invitation covers") {
                    Stepper("\(guest.partySize) \(Format.noun(guest.partySize, "person", "people"))",
                            value: $guest.partySize, in: 1...20)
                }
                Button("Remove guest", role: .destructive) { confirmingDelete = true }
                    .buttonStyle(.tertiary)
                    .foregroundStyle(Palette.textError)
                Spacer()
            }
            .screenStyle()
            .background(Palette.bgCanvas)
            .navigationTitle("Edit guest")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.saveGuest(guest.id, name: guest.name, partySize: guest.partySize)
                        dismiss()
                    }
                    .disabled(guest.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("Remove this guest?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    store.deleteGuest(guest.id)
                    dismiss()
                }
            } message: {
                Text("Their invite link stops working, and their replies are deleted.")
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Adds many guests at once from pasted text. Shows who was found before adding anyone.
struct PasteGuestsSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    private var found: [PastedGuest] {
        var seen = Set(store.data.guests.map { $0.name.lowercased() })
        return PastedGuest.list(from: text).filter { seen.insert($0.name.lowercased()).inserted }
    }

    var body: some View {
        let people = found
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    LabeledField(label: "Guest list", text: $text,
                                 placeholder: "Jessica Avery\nMarcus Lee +1\nThe Diaz family (4)",
                                 helper: "One guest per line. Add “+1” for a guest who’s bringing someone.", multiline: true)
                    if !people.isEmpty {
                        RowGroup {
                            ForEach(people, id: \.self) { person in
                                if person != people.first { RowDivider() }
                                ListRow(title: person.name, subtitle: "Party of \(person.party)", showsChevron: false)
                            }
                        }
                    } else if !text.isEmpty {
                        Text("No new names found. People already invited are skipped.")
                            .font(Typo.subheadline)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .screenStyle()
            }
            .background(Palette.bgCanvas)
            .navigationTitle("Paste a list")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(people.isEmpty ? "Add" : "Add \(people.count)") {
                        store.addGuests(people)
                        dismiss()
                    }
                    .disabled(people.isEmpty)
                }
            }
        }
    }
}
