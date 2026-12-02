import PhotosUI
import SwiftUI

/// Pages the couple opens from Home (the website's "More" section).
enum HomePage: Hashable {
    case wedding, questions, inviteDesign
}

/// Opens one guest's page. Events use their bare UUID, so guests need a type of their own.
struct GuestRoute: Hashable {
    let id: UUID
}

extension View {
    /// Every page a couple tab can push.
    func coupleDestinations() -> some View {
        self
            .navigationDestination(for: UUID.self) { CoupleEventDetailView(eventID: $0) }
            .navigationDestination(for: GuestRoute.self) { GuestDetailView(guestID: $0.id) }
            .navigationDestination(for: HomePage.self) { page in
                switch page {
                case .wedding: WeddingDetailsView()
                case .questions: GuestQuestionsView()
                case .inviteDesign: InviteDesignView()
                }
            }
    }
}

// MARK: - Countdown

/// The big countdown at the top of Home. The couple can add a photo and drag it into place.
struct HeroCountdown: View {
    @Environment(AppStore.self) private var store
    @State private var picked: PhotosPickerItem?
    /// Where the photo is being moved to, in percent. Nil when it isn't being moved.
    @State private var moving: CGPoint?
    @State private var dragStart: CGPoint?
    @State private var photoSize: CGSize = .zero
    @State private var cardSize: CGSize = .zero

    private static let ivory = Color(red: 1, green: 0.992, blue: 0.984)

    var body: some View {
        let photo = store.wedding.photo
        VStack(spacing: Space.xs) {
            ZStack(alignment: .bottomLeading) {
                if let photo {
                    PositionedPhoto(photo: photo, x: position.x, y: position.y) { photoSize = $0 }
                    LinearGradient(colors: [.black.opacity(0.15), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                } else {
                    Palette.bgAccent
                }
                if moving == nil { countdown(onPhoto: photo != nil) } else { moveHint }
            }
            .frame(height: photo == nil ? 140 : 200)
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .onGeometryChange(for: CGSize.self) { $0.size } action: { cardSize = $0 }
            .contentShape(Rectangle())
            .gesture(drag, including: moving == nil ? .none : .all)
            .overlay(alignment: .topTrailing) {
                if moving == nil { buttons(hasPhoto: photo != nil) }
            }
            if moving != nil {
                HStack(spacing: Space.xs) {
                    Button("Cancel") { moving = nil }.buttonStyle(.secondary)
                    Button("Save") {
                        if let moving { store.setPhotoPosition(x: moving.x, y: moving.y) }
                        moving = nil
                    }
                    .buttonStyle(.primary)
                }
            }
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let name = PhotoStore.save(data) {
                    store.setCouplePhoto(name)
                }
                picked = nil
            }
        }
    }

    private var position: CGPoint { moving ?? store.wedding.photoPosition }

    private func countdown(onPhoto: Bool) -> some View {
        let days = Planning.daysUntil(store.wedding.date)
        return VStack(alignment: .leading, spacing: 0) {
            Text("\(abs(days))")
                .font(Typo.hero)
            Text("\(Format.noun(abs(days), "day")) \(days < 0 ? "since" : "until") “I do”")
                .font(Typo.body)
        }
        .foregroundStyle(onPhoto ? Self.ivory : Palette.textOnAccent)
        .padding(Space.md)
        .accessibilityElement(children: .combine)
    }

    private var moveHint: some View {
        Text("Drag the photo to move it")
            .font(Typo.headline)
            .foregroundStyle(Self.ivory)
            .padding(Space.md)
    }

    private func buttons(hasPhoto: Bool) -> some View {
        HStack(spacing: Space.xs) {
            if hasPhoto {
                Button("Move photo") { moving = store.wedding.photoPosition }
                    .font(Typo.footnote.weight(.semibold))
                    .padding(.horizontal, Space.sm)
                    .frame(height: 40)
                    .background(.black.opacity(0.35), in: Capsule())
            }
            PhotosPicker(selection: $picked, matching: .images) {
                Image(systemName: "camera")
                    .font(.system(size: 16, weight: .medium))
                    .frame(width: 40, height: 40)
                    .background(.black.opacity(0.35), in: Circle())
            }
            .accessibilityLabel(hasPhoto ? "Change photo of you two" : "Add a photo of you two")
        }
        .buttonStyle(.plain)
        .foregroundStyle(Self.ivory)
        .padding(Space.sm)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let start = dragStart ?? position
                dragStart = start
                moving = CGPoint(x: shifted(start.x, by: value.translation.width, photoSize.width - cardSize.width),
                                 y: shifted(start.y, by: value.translation.height, photoSize.height - cardSize.height))
            }
            .onEnded { _ in dragStart = nil }
    }

    /// A drag moves the photo under the finger, as far as its hidden part allows.
    private func shifted(_ percent: CGFloat, by distance: CGFloat, _ hidden: CGFloat) -> CGFloat {
        hidden < 1 ? percent : min(100, max(0, percent - distance / hidden * 100))
    }
}

/// A photo that fills its space, showing the part at x% and y% (like the website's crop).
struct PositionedPhoto: View {
    let photo: Image
    let x: CGFloat
    let y: CGFloat
    var onSize: (CGSize) -> Void = { _ in }

    var body: some View {
        GeometryReader { box in
            Color.clear.overlay(alignment: .topLeading) {
                photo
                    .resizable()
                    .scaledToFill()
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { onSize($0) }
                    .alignmentGuide(.leading) { ($0.width - box.size.width) * x / 100 }
                    .alignmentGuide(.top) { ($0.height - box.size.height) * y / 100 }
            }
            .clipped()
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Wedding details

struct WeddingDetailsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picked: PhotosPickerItem?
    @State private var names = ""
    @State private var date = Date()
    @State private var venue = ""
    @State private var hotel = ""
    @State private var parking = ""
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                ScreenHeader(title: "Wedding details", subtitle: "Guests see these on your wedding website.")
                LabeledField(label: "Your names", text: $names, placeholder: "Mia & Ryan")
                FieldBox(label: "Wedding date") {
                    DatePicker("Wedding date", selection: $date, displayedComponents: .date).labelsHidden()
                    Spacer(minLength: 0)
                }
                LabeledField(label: "Venue", text: $venue)
                LabeledField(label: "Where to stay", text: $hotel, placeholder: "Hotels near the venue", multiline: true)
                LabeledField(label: "Parking", text: $parking, placeholder: "Where guests can park", multiline: true)
                photoField
            }
            .screenStyle()
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Palette.bgCanvas)
        .navigationBarTitleDisplayMode(.inline)
        .pinnedFooter {
            Button("Save changes", action: save)
                .buttonStyle(.primary)
                .disabled(names.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            let w = store.wedding
            names = w.coupleNames; date = w.date; venue = w.venue; hotel = w.hotelInfo; parking = w.parkingInfo
        }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let name = PhotoStore.save(data) {
                    store.setCouplePhoto(name)
                }
                picked = nil
            }
        }
    }

    private var photoField: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("Your photo")
                .font(Typo.footnote)
                .foregroundStyle(Palette.textSecondary)
            if let photo = store.wedding.photo {
                PositionedPhoto(photo: photo, x: store.wedding.photoPosition.x, y: store.wedding.photoPosition.y)
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            }
            let pickLabel = store.wedding.photo == nil ? "Choose a photo" : "Change photo"
            PhotosPicker(selection: $picked, matching: .images) {
                Text(pickLabel)
            }
            .buttonStyle(.secondary)
            if store.wedding.photo != nil {
                Button("Remove photo", role: .destructive) { store.setCouplePhoto(nil) }
                    .buttonStyle(.tertiary)
            }
            Text("Guests see it on the home page of their invite.")
                .font(Typo.footnote)
                .foregroundStyle(Palette.textTertiary)
        }
    }

    private func save() {
        var w = store.wedding
        w.coupleNames = names.trimmingCharacters(in: .whitespaces)
        w.date = date
        w.venue = venue.trimmingCharacters(in: .whitespaces)
        w.hotelInfo = hotel.trimmingCharacters(in: .whitespacesAndNewlines)
        w.parkingInfo = parking.trimmingCharacters(in: .whitespacesAndNewlines)
        store.updateWedding(w)
        dismiss()
    }
}

// MARK: - Guest questions

struct GuestQuestionsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let questions = store.data.questions.sorted {
            ($0.answer == nil ? 0 : 1, $1.askedAt) < ($1.answer == nil ? 0 : 1, $0.askedAt)
        }
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                ScreenHeader(title: "Guest questions",
                             subtitle: "Your answer shows up on the guest’s invite, so they don’t have to text you.")
                if questions.isEmpty {
                    Text("No questions yet. Guests can ask you anything from their invite.")
                        .font(Typo.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                }
                ForEach(questions) { QuestionAnswerCard(question: $0) }
            }
            .screenStyle()
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await store.sync() }
        .background(Palette.bgCanvas)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A guest's question with a box to answer it or change the answer.
struct QuestionAnswerCard: View {
    @Environment(AppStore.self) private var store
    let question: GuestQuestion
    @State private var reply: String

    init(question: GuestQuestion) {
        self.question = question
        _reply = State(initialValue: question.answer ?? "")
    }

    private var trimmed: String { reply.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Panel {
            Text(about)
                .font(Typo.footnote)
                .foregroundStyle(Palette.textSecondary)
            Text(question.text)
                .font(Typo.headline)
                .foregroundStyle(Palette.textPrimary)
            LabeledField(label: "Your answer", text: $reply, multiline: true)
            Button(question.answer == nil ? "Send answer" : "Update answer") { store.answer(question.id, with: reply) }
                .buttonStyle(.primary)
                .disabled(trimmed.isEmpty || trimmed == question.answer)
        }
    }

    private var about: String {
        [store.guestName(question.guestID), question.eventID.flatMap(store.event)?.name, Format.dayShort(question.askedAt)]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

// MARK: - Thank-you notes

struct ThankYouSection: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let gifts = store.gifts.sorted { ($0.thankYouSent ? 1 : 0, $1.givenAt) < ($1.thankYouSent ? 1 : 0, $0.givenAt) }
        if !gifts.isEmpty {
            let due = gifts.filter { !$0.thankYouSent }.count
            VStack(alignment: .leading, spacing: Space.xs) {
                SectionTitle("Thank-you notes")
                Text(due == 0 ? "All thank-yous sent."
                     : "\(due) \(Format.noun(due, "thank-you")) to send. Tick a gift once you’ve sent the note.")
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.textSecondary)
                RowGroup {
                    ForEach(gifts) { gift in
                        if gift.id != gifts.first?.id { RowDivider() }
                        ThankYouRow(gift: gift)
                    }
                }
            }
        }
    }
}

/// A gift from a guest. Tap to mark its thank-you note as sent.
struct ThankYouRow: View {
    @Environment(AppStore.self) private var store
    let gift: RegistryGift

    var body: some View {
        let item = store.data.registry.first { $0.id == gift.itemID }
        let name = item?.name ?? "A gift"
        let from = gift.guestID.map(store.guestName) ?? "A guest"
        Button {
            store.setThankYouSent(gift.id, !gift.thankYouSent)
        } label: {
            HStack(spacing: 0) {
                ListRow(title: item?.isFund == true ? "\(name) · \(Format.price(gift.amount))" : name,
                        subtitle: "From \(from) · \(Format.dayShort(gift.givenAt)) · \(gift.thankYouSent ? "Thank-you sent" : "Thank-you due")"
                            + (gift.note.isEmpty ? "" : "\n“\(gift.note)”"),
                        showsChevron: false)
                Image(systemName: gift.thankYouSent ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(gift.thankYouSent ? Palette.textSuccess : Palette.iconInactive)
                    .padding(.trailing, Space.md)
            }
        }
        .buttonStyle(.plain)
        .accessibilityValue(gift.thankYouSent ? "Thank-you sent" : "Thank-you due")
        .accessibilityHint("Marks the thank-you note as sent or not sent")
    }
}

// MARK: - Registries at other stores

struct OtherStoresSection: View {
    @Environment(AppStore.self) private var store
    @State private var name = ""
    @State private var address = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            SectionTitle("Registries at other stores")
            Text("Guests see these next to your gift list.")
                .font(Typo.footnote)
                .foregroundStyle(Palette.textSecondary)
            if !store.registryLinks.isEmpty {
                RowGroup {
                    ForEach(store.registryLinks) { link in
                        if link.id != store.registryLinks.first?.id { RowDivider() }
                        HStack(spacing: 0) {
                            if let url = URL(string: link.url) {
                                Link(destination: url) {
                                    ListRow(title: link.name, subtitle: url.host, showsChevron: false)
                                }
                                .buttonStyle(.plain)
                            }
                            Button("Remove") { store.deleteRegistryLink(link.id) }
                                .font(Typo.subheadline)
                                .foregroundStyle(Palette.textSecondary)
                                .frame(minHeight: 44)
                                .padding(.trailing, Space.md)
                                .accessibilityLabel("Remove \(link.name)")
                        }
                    }
                }
            }
            LabeledField(label: "Store", text: $name, placeholder: "e.g. Crate & Barrel")
            LabeledField(label: "Link", text: $address, placeholder: "https://", error: error)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onChange(of: address) { error = nil }
            Button("Link registry") {
                if store.addRegistryLink(address, name: name) {
                    name = ""
                    address = ""
                } else {
                    error = "That doesn’t look like a web address. It should start with https://"
                }
            }
            .buttonStyle(.secondary)
            .disabled(address.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}
