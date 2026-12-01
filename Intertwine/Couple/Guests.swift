import SwiftUI
import UniformTypeIdentifiers

// MARK: - Guests (couple)

struct GuestsView: View {
    @Environment(AppStore.self) private var store
    @State private var addingGuest = false
    @State private var pickingContacts = false
    @State private var pasting = false
    @State private var choosingFile = false
    @State private var imported: Imported?

    private struct Imported: Identifiable {
        let id = UUID()
        let people: [PastedGuest]
    }

    var body: some View {
        let guests = store.data.guests
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    ScreenHeader(title: "Guests", subtitle: guests.isEmpty ? "Everyone you’re inviting"
                        : "\(guests.count) \(Format.noun(guests.count, "invitation")) · up to \(store.totalInvitedPeople) \(Format.noun(store.totalInvitedPeople, "person", "people"))")
                    Menu {
                        Button("Add one guest", systemImage: "plus") { addingGuest = true }
                        Button("Choose from contacts", systemImage: "person.crop.circle.badge.plus") { pickingContacts = true }
                        Button("Paste a list", systemImage: "doc.on.clipboard") { pasting = true }
                        Button("Import a contacts file", systemImage: "square.and.arrow.down") { choosingFile = true }
                    } label: {
                        Text("Add guests")
                    }
                    .menuStyle(.button)
                    .buttonStyle(.primary)

                    if guests.isEmpty {
                        Panel {
                            Text("No guests yet. Each guest you add gets a personal link to your wedding website.")
                                .font(Typo.subheadline)
                                .foregroundStyle(Palette.textSecondary)
                        }
                    } else {
                        RowGroup {
                            ForEach(guests) { guest in
                                if guest.id != guests.first?.id { RowDivider() }
                                NavigationLink(value: GuestRoute(id: guest.id)) {
                                    ListRow(title: guest.name, subtitle: "Party of \(guest.partySize) · \(progress(guest))")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .screenStyle()
            }
            .refreshable { await store.sync() }
            .background(Palette.bgCanvas)
            .toolbar(.hidden, for: .navigationBar)
            .coupleDestinations()
            .sheet(isPresented: $pasting) { PasteGuestsSheet() }
            .sheet(item: $imported) { ImportGuestsSheet(people: $0.people) }
            .sheet(isPresented: $addingGuest) { AddGuestSheet() }
            .background { ContactPicker(isPresented: $pickingContacts) { store.addGuests(named: $0) } }
            .fileImporter(isPresented: $choosingFile,
                          allowedContentTypes: [.vCard, .commaSeparatedText, .plainText]) { result in
                guard case .success(let url) = result else { return }
                var seen = Set(store.data.guests.map { $0.name.lowercased() })
                imported = Imported(people: ContactsFile.people(in: url).filter { seen.insert($0.name.lowercased()).inserted })
            }
        }
    }

    private func progress(_ guest: Guest) -> String {
        let events = store.publishedEvents.filter(\.rsvpRequired)
        let replied = events.filter { store.rsvp(for: $0.id, guestID: guest.id) != nil }.count
        if replied == 0 {
            guard store.data.remoteWeddingID != nil else { return "No replies yet" }
            return store.isOnline(guest) ? "Invite link ready" : "Not online yet"
        }
        return replied == events.count ? "All replied" : "\(replied) of \(events.count) replied"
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
                PartyField(size: $partySize)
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
