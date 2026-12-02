import Foundation
import Observation
import UIKit

/// The app's single source of truth. Views read it from the environment and call its
/// methods to make changes; every change is saved to disk right away.
@MainActor
@Observable
final class AppStore {
    private(set) var data: AppData

    /// Which side of the app is showing. nil = show the role picker.
    private(set) var role: Role?

    private static let roleKey = "intertwine.role"
    @ObservationIgnored private let fileURL: URL

    func switchRole(to newRole: Role?) {
        role = newRole
        UserDefaults.standard.set(newRole?.rawValue, forKey: Self.roleKey)
    }

    init(fileURL: URL? = nil) {
        let url = fileURL ?? Self.defaultFileURL
        self.fileURL = url
        if let saved = try? Data(contentsOf: url),
           var decoded = try? JSONDecoder().decode(AppData.self, from: saved) {
            if decoded.isDemo != false { Self.addSamplePhotos(to: &decoded) }
            data = decoded
        } else {
            data = SampleData.make()
        }
        role = UserDefaults.standard.string(forKey: Self.roleKey).flatMap(Role.init(rawValue:))
        updateReminders()
    }

    /// Demo data saved by builds before the sample photos existed doesn't name them; fill them in.
    private static func addSamplePhotos(to data: inout AppData) {
        if data.wedding.couplePhoto == nil { data.wedding.couplePhoto = Brand.couplePhoto }
        for index in data.events.indices
        where data.events[index].samplePhoto == nil && data.events[index].photoFileName == nil {
            data.events[index].samplePhoto = Brand.photo(for: data.events[index].name)
        }
    }

    private static var defaultFileURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("intertwine.json")
    }

    private func change(_ edit: (inout AppData) -> Void) {
        edit(&data)
        editCount += 1
        do {
            let encoded = try JSONEncoder().encode(data)
            try encoded.write(to: fileURL, options: .atomic)
        } catch {
            print("Couldn't save: \(error)")
        }
        updateReminders()
    }

    @ObservationIgnored private var remindersTask: Task<Void, Never>?

    /// Re-plans phone reminders shortly after changes stop coming in.
    private func updateReminders() {
        remindersTask?.cancel()
        let snapshot = data
        remindersTask = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            WidgetData.update(from: self)
            await Reminders.update(for: snapshot)
        }
    }

    // MARK: - Reading

    var wedding: Wedding { data.wedding }

    var currentGuest: Guest {
        data.guests.first { $0.id == data.currentGuestID }
            ?? data.guests.first
            // A couple's own wedding has no demo guest; the guest view is then a preview.
            ?? Guest(id: data.currentGuestID, name: "Guest")
    }

    var isDemo: Bool { data.isDemo != false }

    func event(_ id: UUID) -> WeddingEvent? {
        data.events.first { $0.id == id }
    }

    /// Events sorted by date; events without a date go last.
    var eventsByDate: [WeddingEvent] {
        data.events.sorted { a, b in
            switch (a.startDate, b.startDate) {
            case let (x?, y?): return x < y
            case (nil, _?): return false
            case (_?, nil): return true
            case (nil, nil): return a.name < b.name
            }
        }
    }

    var draftEvents: [WeddingEvent] { eventsByDate.filter { $0.status == .draft } }
    var publishedEvents: [WeddingEvent] { eventsByDate.filter { $0.status == .published } }

    var nextPublishedEvent: WeddingEvent? {
        let now = Date()
        return publishedEvents.first { ($0.startDate ?? .distantPast) >= now } ?? publishedEvents.last
    }

    var daysUntilWedding: Int {
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.startOfDay(for: data.wedding.date)
        return max(0, Calendar.current.dateComponents([.day], from: start, to: end).day ?? 0)
    }

    func rsvp(for eventID: UUID, guestID: UUID) -> RSVP? {
        data.rsvps.first { $0.eventID == eventID && $0.guestID == guestID }
    }

    func myRSVP(for eventID: UUID) -> RSVP? {
        rsvp(for: eventID, guestID: currentGuest.id)
    }

    /// RSVP summary for the couple: attending people, declined guests, guests still to reply.
    func rsvpCounts(for event: WeddingEvent) -> (attending: Int, declined: Int, pending: Int) {
        let replies = data.rsvps.filter { $0.eventID == event.id }
        let attending = replies.filter(\.attending).reduce(0) { $0 + $1.partyCount }
        let declined = replies.filter { !$0.attending }.count
        let pending = max(0, data.guests.count - replies.count)
        return (attending, declined, pending)
    }

    var totalInvitedPeople: Int { data.guests.reduce(0) { $0 + $1.partySize } }

    /// Replies to events guests can see.
    var publishedReplies: Int { publishedEvents.reduce(0) { sum, e in sum + data.rsvps.filter { $0.eventID == e.id }.count } }

    /// "12 attending · 1 can’t go · 4 waiting"
    func rsvpLine(_ event: WeddingEvent) -> String {
        guard event.rsvpRequired else { return "No RSVP needed" }
        let counts = rsvpCounts(for: event)
        return "\(counts.attending) attending · \(counts.declined) can’t go · \(counts.pending) waiting"
    }

    /// Published events where the current guest still owes a reply.
    var eventsNeedingMyReply: [WeddingEvent] {
        publishedEvents.filter { $0.rsvpRequired && myRSVP(for: $0.id) == nil }
    }

    var unansweredQuestions: [GuestQuestion] {
        data.questions.filter { $0.answer == nil }.sorted { $0.askedAt > $1.askedAt }
    }

    var myQuestions: [GuestQuestion] {
        data.questions.filter { $0.guestID == currentGuest.id }.sorted { $0.askedAt > $1.askedAt }
    }

    func guestName(_ id: UUID) -> String {
        data.guests.first { $0.id == id }?.name ?? "A guest"
    }

    // MARK: - Couple actions

    /// Adds or replaces an event, keeping it as a draft.
    func saveDraft(_ event: WeddingEvent) {
        var draft = event
        if draft.name.trimmingCharacters(in: .whitespaces).isEmpty { draft.name = draft.type }
        upsert(draft)
    }

    /// Adds or replaces an event and makes it visible to guests.
    func publish(_ event: WeddingEvent) {
        var live = event
        live.status = .published
        upsert(live)
        let isFirstPublish = event.status == .draft
        if isFirstPublish && !isDemo {
            // The first time, iOS asks whether Intertwine may send reminders.
            Task {
                await Reminders.askPermission()
                updateReminders()
            }
        }
        if isFirstPublish {
            coupleChange { data in
                data.updates.insert(
                    WeddingUpdate(title: "\(live.name) added", detail: live.day.map { Format.dayShort($0) } ?? "New event"),
                    at: 0)
            }
        }
    }

    /// Hides a published event from guests again. Their replies are kept.
    func unpublish(_ id: UUID) {
        guard var event = event(id) else { return }
        event.status = .draft
        upsert(event)
    }

    private func upsert(_ event: WeddingEvent) {
        coupleChange { data in
            let old = data.events.first { $0.id == event.id }
            if data.remoteWeddingID != nil,
               (old?.moodPhotos ?? []) != (event.moodPhotos ?? []) || (old?.moodLink ?? "") != (event.moodLink ?? "") {
                data.changedMoodIDs = Array(Set((data.changedMoodIDs ?? []) + [event.id]))
            }
            if let index = data.events.firstIndex(where: { $0.id == event.id }) {
                data.events[index] = event
            } else {
                data.events.append(event)
            }
        }
        removeUnusedPhotos()
    }

    func deleteEvent(_ id: UUID) {
        coupleChange { data in
            data.events.removeAll { $0.id == id }
            data.rsvps.removeAll { $0.eventID == id }
            // Its to-dos and vendors stay, without the event (the database does the same).
            data.tasks = data.tasks?.map { var t = $0; if t.eventID == id { t.eventID = nil }; return t }
            data.vendors = data.vendors?.map { var v = $0; if v.eventID == id { v.eventID = nil }; return v }
            if data.remoteWeddingID != nil { data.deletedEventIDs = (data.deletedEventIDs ?? []) + [id] }
        }
        removeUnusedPhotos()
    }

    private func removeUnusedPhotos() {
        var used = Set(data.events.compactMap(\.photoFileName) + data.events.flatMap(\.moodFiles))
        if let couple = data.wedding.couplePhotoFileName { used.insert(couple) }
        PhotoStore.removeUnused(keeping: used)
    }

    /// Sets (or with nil, removes) the photo of the couple on their Home.
    func setCouplePhoto(_ fileName: String?) {
        change { data in
            data.wedding.couplePhotoFileName = fileName
            data.wedding.remotePhotoURL = nil
            data.wedding.photoPosX = nil
            data.wedding.photoPosY = nil
            if fileName == nil { data.wedding.couplePhoto = nil }
            if data.remoteWeddingID != nil { data.needsUpload = true }
        }
        Task { await sync() }
        removeUnusedPhotos()
    }

    /// Which part of the couple photo shows when it's cropped, in percent.
    func setPhotoPosition(x: Double, y: Double) {
        coupleChange { data in
            data.wedding.photoPosX = x.rounded()
            data.wedding.photoPosY = y.rounded()
        }
    }

    func addGuest(named name: String, partySize: Int) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        coupleChange { $0.guests.append(Guest(name: trimmed, partySize: max(1, partySize), inviteCode: Supabase.makeInviteCode())) }
    }

    func saveGuest(_ id: UUID, name: String, partySize: Int) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        coupleChange { data in
            guard let index = data.guests.firstIndex(where: { $0.id == id }) else { return }
            data.guests[index].name = trimmed
            data.guests[index].partySize = min(20, max(1, partySize))
        }
    }

    func deleteGuest(_ id: UUID) {
        coupleChange { data in
            data.guests.removeAll { $0.id == id }
            data.rsvps.removeAll { $0.guestID == id }
            data.gifts = data.gifts?.map { var g = $0; if g.guestID == id { g.guestID = nil }; return g }
            if data.remoteWeddingID != nil { data.deletedGuestIDs = (data.deletedGuestIDs ?? []) + [id] }
        }
    }

    /// Adds guests from a pasted list, skipping names already invited.
    func addGuests(_ people: [PastedGuest]) {
        var seen = Set(data.guests.map { $0.name.lowercased() })
        let new = people.filter { seen.insert($0.name.lowercased()).inserted }
        guard !new.isEmpty else { return }
        coupleChange { data in
            data.guests += new.map { Guest(name: $0.name, partySize: $0.party, inviteCode: Supabase.makeInviteCode()) }
        }
    }

    // MARK: - Planning (couple only)

    var tasks: [PlanTask] { data.tasks ?? [] }
    var vendors: [Vendor] { data.vendors ?? [] }

    /// Earliest due date first; to-dos without one go last, in the order they were added.
    func byDue(_ list: [PlanTask]) -> [PlanTask] {
        list.enumerated().sorted { a, b in
            let x = a.element.due ?? .distantFuture, y = b.element.due ?? .distantFuture
            return x == y ? a.offset < b.offset : x < y
        }.map(\.element)
    }

    var openTasks: [PlanTask] { byDue(tasks.filter { !$0.done }) }

    /// Overdue or due in the next two weeks (shown on Home).
    var tasksDueSoon: [PlanTask] {
        openTasks.filter { $0.due.map { Planning.daysUntil($0) <= 14 } ?? false }
    }

    func saveTasks(_ list: [PlanTask]) {
        // The database allows 300 characters.
        let clean = list.map { var t = $0; t.title = Planning.trim(t.title, to: 300); return t }.filter { !$0.title.isEmpty }
        guard !clean.isEmpty else { return }
        coupleChange { data in
            for task in clean {
                if let index = data.tasks?.firstIndex(where: { $0.id == task.id }) {
                    data.tasks?[index] = task
                } else {
                    data.tasks = (data.tasks ?? []) + [task]
                }
            }
            if data.remoteWeddingID != nil {
                data.changedTaskIDs = Array(Set((data.changedTaskIDs ?? []) + clean.map(\.id)))
            }
        }
    }

    func deleteTask(_ id: UUID) {
        coupleChange { data in
            data.tasks?.removeAll { $0.id == id }
            if data.remoteWeddingID != nil { data.deletedTaskIDs = (data.deletedTaskIDs ?? []) + [id] }
        }
    }

    func saveVendor(_ vendor: Vendor) {
        var v = vendor
        v.name = Planning.trim(v.name, to: 300)
        v.notes = Planning.trim(v.notes, to: 5000)
        guard !v.name.isEmpty else { return }
        coupleChange { data in
            if let index = data.vendors?.firstIndex(where: { $0.id == v.id }) {
                data.vendors?[index] = v
            } else {
                data.vendors = (data.vendors ?? []) + [v]
            }
            if data.remoteWeddingID != nil {
                data.changedVendorIDs = Array(Set((data.changedVendorIDs ?? []) + [v.id]))
            }
        }
    }

    func deleteVendor(_ id: UUID) {
        coupleChange { data in
            data.vendors?.removeAll { $0.id == id }
            if data.remoteWeddingID != nil { data.deletedVendorIDs = (data.deletedVendorIDs ?? []) + [id] }
        }
    }

    func answer(_ questionID: UUID, with text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        coupleChange { data in
            if let index = data.questions.firstIndex(where: { $0.id == questionID }) {
                data.questions[index].answer = trimmed
            }
        }
    }

    // MARK: - Registry (Figma: CR1–CR4)

    var gifts: [RegistryGift] { data.gifts ?? [] }
    var registryLinks: [RegistryLink] { data.registryLinks ?? [] }
    var registryGifts: [RegistryItem] { data.registry.filter { !$0.isFund } }
    var registryFunds: [RegistryItem] { data.registry.filter(\.isFund) }

    func gifts(for item: RegistryItem) -> [RegistryGift] {
        gifts.filter { $0.itemID == item.id }
    }

    /// A gift is taken once the couple marks it bought or a guest says they'll get it.
    func isTaken(_ item: RegistryItem) -> Bool {
        !item.isFund && (item.purchased || !gifts(for: item).isEmpty)
    }

    /// Money put toward a cash fund so far.
    func raised(_ item: RegistryItem) -> Int {
        gifts(for: item).reduce(0) { $0 + $1.amount }
    }

    var takenGiftCount: Int { registryGifts.filter(isTaken).count }
    var fundsRaised: Int { registryFunds.reduce(0) { $0 + raised($1) } }

    /// "$449 · Bought", "$180 · Available" or "$1,240 of $3,000" (Figma: CR1).
    func registrySubtitle(_ item: RegistryItem) -> String {
        if item.isFund { return "\(Format.price(raised(item))) of \(Format.price(item.price))" }
        return "\(Format.price(item.price)) · \(giftStatus(item))"
    }

    private func giftStatus(_ item: RegistryItem) -> String {
        if item.purchased { return "You have it" }
        guard let gift = gifts(for: item).first else { return "Available" }
        return "\(gift.guestID.map(guestName) ?? "A guest") is getting it"
    }

    /// Adds a gift or fund, or saves changes to one.
    func saveRegistryItem(_ item: RegistryItem) {
        var clean = item
        clean.name = clean.name.trimmingCharacters(in: .whitespaces)
        clean.link = clean.link.trimmingCharacters(in: .whitespaces)
        clean.note = clean.note.trimmingCharacters(in: .whitespacesAndNewlines)
        clean.price = max(0, clean.price)
        if clean.isFund { clean.purchased = false }
        guard !clean.name.isEmpty else { return }
        coupleChange { data in
            if let index = data.registry.firstIndex(where: { $0.id == clean.id }) {
                data.registry[index] = clean
            } else {
                data.registry.append(clean)
            }
        }
    }

    func deleteRegistryItem(_ id: UUID) {
        coupleChange { data in
            data.registry.removeAll { $0.id == id }
            data.gifts?.removeAll { $0.itemID == id }
            if data.remoteWeddingID != nil { data.deletedRegistryIDs = (data.deletedRegistryIDs ?? []) + [id] }
        }
    }

    func togglePurchased(_ itemID: UUID) {
        coupleChange { data in
            if let index = data.registry.firstIndex(where: { $0.id == itemID }) {
                data.registry[index].purchased.toggle()
            }
        }
    }

    func setThankYouSent(_ giftID: UUID, _ sent: Bool) {
        coupleChange { data in
            guard let index = data.gifts?.firstIndex(where: { $0.id == giftID }) else { return }
            data.gifts?[index].thankYouSent = sent
            if data.remoteWeddingID != nil {
                data.changedGiftIDs = Array(Set((data.changedGiftIDs ?? []) + [giftID]))
            }
        }
    }

    /// Links a registry at another store. Returns false when the address isn't a web link.
    @discardableResult
    func addRegistryLink(_ text: String, name: String = "") -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let full = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let url = URL(string: full), let host = url.host, host.contains("."),
              ["http", "https"].contains(url.scheme) else { return false }
        let typed = name.trimmingCharacters(in: .whitespaces)
        let name = typed.isEmpty ? host.replacingOccurrences(of: "www.", with: "") : typed
        coupleChange { data in
            data.registryLinks = (data.registryLinks ?? []) + [RegistryLink(name: name, url: url.absoluteString)]
        }
        return true
    }

    func deleteRegistryLink(_ id: UUID) {
        coupleChange { data in
            data.registryLinks?.removeAll { $0.id == id }
            if data.remoteWeddingID != nil { data.deletedLinkIDs = (data.deletedLinkIDs ?? []) + [id] }
        }
    }

    // MARK: - Guest actions

    func sendRSVP(eventID: UUID, attending: Bool, partyCount: Int, note: String) {
        let guest = currentGuest
        let reply = RSVP(eventID: eventID, guestID: guest.id, attending: attending,
                         partyCount: attending ? max(1, partyCount) : 0, note: note)
        change { data in
            data.rsvps.removeAll { $0.eventID == eventID && $0.guestID == guest.id }
            data.rsvps.append(reply)
        }
        sendAsGuest("guest_rsvp", GuestRSVPArguments(code: guest.inviteCode ?? "", event: eventID, attending: attending,
                                                      party_count: reply.partyCount, note: note))
    }

    func ask(_ text: String, about eventID: UUID?) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let guest = currentGuest
        let question = GuestQuestion(guestID: guest.id, eventID: eventID, text: trimmed)
        // Online, the question comes back from the database on the next sync, so it isn't added twice.
        if previewSendsForReal {
            sendAsGuest("guest_ask", GuestAskArguments(code: guest.inviteCode ?? "", question: trimmed, event: eventID))
        } else {
            change { $0.questions.append(question) }
        }
    }

    /// In the couple's guest preview of an online wedding, replies count as that guest's real
    /// ones, just like on the website.
    var previewSendsForReal: Bool { isSyncing && currentGuest.inviteCode != nil }

    /// Sends a guest reply to the database the way the website does, then syncs so the couple's
    /// screens show it.
    private func sendAsGuest<T: Encodable & Sendable>(_ function: String, _ arguments: T) {
        guard previewSendsForReal, let session else { return }
        Task {
            do {
                try await REST(session: session).call(function, arguments)
            } catch {
                syncState = .failed(error.localizedDescription)
            }
            await sync()
        }
    }

    // MARK: - Onboarding

    /// Replaces whatever is on the phone with the couple's own, empty wedding. When they're
    /// signed in, it's also created in the database.
    func setUpWedding(_ wedding: Wedding, account: CoupleAccount?) {
        coupleChange { data in
            data = SampleData.empty(wedding: wedding, account: account)
            if self.session != nil {
                data.remoteWeddingID = UUID()
                data.needsUpload = true
            }
        }
        removeUnusedPhotos()
    }

    func updateWedding(_ wedding: Wedding) {
        coupleChange { $0.wedding = wedding }
    }

    /// Picks the invite design guests see (website and invite card).
    func setInviteStyle(_ style: InviteStyle) {
        coupleChange { data in
            data.wedding.inviteStyle = style.rawValue
            data.changedInviteStyle = true
        }
    }

    /// Saves the couple's own design ("Make your own") and picks it.
    func setInviteCustom(_ custom: InviteCustom) {
        coupleChange { data in
            data.wedding.inviteStyle = "custom"
            data.wedding.inviteCustom = custom
            data.changedInviteStyle = true
        }
    }

    func addGuests(named names: [String]) {
        let existing = Set(data.guests.map(\.name))
        let new = names
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !existing.contains($0) }
        guard !new.isEmpty else { return }
        coupleChange { data in
            data.guests.append(contentsOf: new.map { Guest(name: $0, inviteCode: Supabase.makeInviteCode()) })
        }
    }

    // MARK: - Demo

    func resetDemo() {
        change { $0 = SampleData.make() }
        removeUnusedPhotos()
        signOutOfDatabase()
    }

    /// Loads Mia & Ryan's sample wedding and opens one side of it.
    func startDemo(as role: Role) {
        resetDemo()
        switchRole(to: role)
    }

    // MARK: - Account and syncing (see Sync.swift)

    /// The signed-in couple, if any. A wedding syncs only while they're signed in.
    private(set) var session: Session? = SessionStore.load()
    private(set) var syncState: SyncState = .idle
    private(set) var lastSynced: Date?

    enum SyncState: Equatable {
        case idle, syncing
        case failed(String)
    }

    /// The saved sign-in has ended. The wedding stays on the phone until they sign in again.
    private(set) var signInEnded = false

    var needsSignIn: Bool { data.remoteWeddingID != nil && (session == nil || signInEnded) }

    /// Changes that are only on this phone so far.
    var hasUnsyncedChanges: Bool { data.remoteWeddingID != nil && data.needsUpload == true }

    /// Whether the website knows this guest, so their invite link works.
    func isOnline(_ guest: Guest) -> Bool {
        guard data.remoteWeddingID != nil else { return false }
        guard let synced = data.synced else { return data.needsUpload != true }
        return synced.guests.contains { $0.id == guest.id && $0.inviteCode == guest.inviteCode }
    }

    var isSyncing: Bool { data.remoteWeddingID != nil && session != nil }
    var signedInEmail: String? { session?.email }

    @ObservationIgnored private var editCount = 0
    @ObservationIgnored private var syncRunning = false
    @ObservationIgnored private var syncAgain = false
    @ObservationIgnored private var deletingAccount = false

    /// A couple's change: saved on the phone, then sent to the database.
    private func coupleChange(_ edit: (inout AppData) -> Void) {
        change { data in
            edit(&data)
            if data.remoteWeddingID != nil { data.needsUpload = true }
        }
        Task { await sync() }
    }

    func createAccount(email: String, password: String) async throws {
        setSession(try await Auth.signUp(email: email, password: password))
    }

    /// Signs in and loads the couple's wedding. Returns false when the account has no
    /// wedding yet, so onboarding can go on to set one up.
    func signIn(email: String, password: String) async throws -> Bool {
        let session = try await Auth.signIn(email: email, password: password)
        setSession(session)
        guard let weddingID = try await Sync.findWedding(as: REST(session: session)) else { return false }
        var fresh = SampleData.empty(
            wedding: Wedding(coupleNames: "", date: Date(), venue: "", hotelInfo: "", parkingInfo: ""), account: nil)
        fresh.remoteWeddingID = weddingID
        let downloaded = try await Sync.download(into: fresh, weddingID: weddingID, as: REST(session: session))
        change { data in
            data = downloaded
            data.synced = SyncedCopy(downloaded)
        }
        removeUnusedPhotos()
        lastSynced = Date()
        switchRole(to: .couple)
        return true
    }

    /// Signs in without loading the account's wedding, for putting this phone's wedding online.
    func signInKeepingWedding(email: String, password: String) async throws {
        setSession(try await Auth.signIn(email: email, password: password))
    }

    /// Signs in again after the sign-in ended, keeping the wedding on this phone and sending its
    /// changes. Only the account the wedding belongs to can do this.
    func signInAgain(email: String, password: String) async throws {
        guard let weddingID = data.remoteWeddingID else { return }
        while syncRunning { try await Task.sleep(for: .milliseconds(100)) }
        let known = session
        let fresh = try await Auth.signIn(email: known?.email ?? email, password: password)
        var same = known?.userID == fresh.userID
        if known == nil { same = try await Sync.owns(weddingID, as: REST(session: fresh)) }
        guard data.remoteWeddingID == weddingID else { return }
        guard same else {
            throw SupabaseError.server("This wedding belongs to a different account. Nothing on this phone was changed.")
        }
        setSession(fresh)
        await sync()
    }

    /// Puts a wedding that so far lived only on this phone into the signed-in couple's account,
    /// and gives every guest a personal website link.
    func moveWeddingOnline() {
        guard session != nil, data.remoteWeddingID == nil else { return }
        coupleChange { data in
            data.remoteWeddingID = UUID()
            data.synced = nil
            data.isDemo = false
            data.changedTaskIDs = data.tasks?.map(\.id)
            data.changedVendorIDs = data.vendors?.map(\.id)
            data.changedMoodIDs = data.events.map(\.id)
            for index in data.guests.indices where data.guests[index].inviteCode == nil {
                data.guests[index].inviteCode = Supabase.makeInviteCode()
            }
        }
    }

    /// Signs out and takes the wedding off this phone (it stays safe in the database).
    func signOut() {
        change { $0 = SampleData.make() }
        removeUnusedPhotos()
        signOutOfDatabase()
        switchRole(to: nil)
    }

    /// Deletes the account, its weddings and their photos for good, then clears this phone.
    /// The password is checked first. If anything fails, the phone keeps its copy.
    func deleteAccount(password: String) async throws {
        guard let current = session, !deletingAccount else { return }
        // No syncing from here on: an upload could put the wedding back.
        deletingAccount = true
        defer { deletingAccount = false }
        while syncRunning { try await Task.sleep(for: .milliseconds(100)) }

        let fresh: Session
        do {
            fresh = try await Auth.signIn(email: current.email, password: password)
        } catch SupabaseError.offline {
            throw SupabaseError.server("You’re offline. Connect to the internet and try again. Nothing was deleted.")
        }
        guard fresh.userID == current.userID else { throw SupabaseError.notSignedIn }
        setSession(fresh)
        let db = REST(session: fresh)

        let weddings: [UUID]
        do {
            // Changes nothing: makes sure the last step is available before any photo is removed.
            try await db.call("delete_account", ["really": false])
            weddings = try await Sync.allWeddings(as: db)
        } catch {
            throw SupabaseError.server("Your account can’t be deleted right now. Nothing was deleted. Try again later.")
        }

        var askedToDelete = false
        do {
            for wedding in weddings { try await db.deletePhotos(wedding: wedding) }
            askedToDelete = true
            try await db.call("delete_account", ["really": true])
        } catch {
            // Photos may be gone online, so the next sync sends this phone's copies again.
            change { data in
                data.uploadedPhotos = nil
                if data.remoteWeddingID != nil { data.needsUpload = true }
            }
            if askedToDelete, case SupabaseError.offline = error {
                throw SupabaseError.server("The connection dropped before we heard back. Try again. If your password no longer works, your account is already deleted and you can sign out.")
            }
            throw SupabaseError.server("Your account wasn’t deleted, but some photos may have been removed. Try again.")
        }
        signOut()
        PhotoStore.removeAll()
    }

    private func signOutOfDatabase() {
        setSession(nil)
        syncState = .idle
        lastSynced = nil
    }

    private func setSession(_ new: Session?) {
        session = new
        signInEnded = false
        SessionStore.save(new)
    }

    /// Uploads the couple's changes, then downloads guests' RSVPs and questions.
    /// Safe to call any time; it does nothing for the demo or a phone-only wedding.
    ///
    /// Runs in its own task, with a little extra time from iOS, so leaving the app or the screen
    /// can't stop it between renewing the sign-in and saving the new one.
    func sync() async {
        var background = UIBackgroundTaskIdentifier.invalid
        func end() {
            guard background != .invalid else { return }
            UIApplication.shared.endBackgroundTask(background)
            background = .invalid
        }
        background = UIApplication.shared.beginBackgroundTask(withName: "Sync") { MainActor.assumeIsolated { end() } }
        await Task { await runSync() }.value
        end()
    }

    private func runSync() async {
        guard !deletingAccount, let weddingID = data.remoteWeddingID else { return }
        guard !needsSignIn, var session else {
            syncState = .failed(SupabaseError.notSignedIn.errorDescription!)
            return
        }
        if syncRunning { syncAgain = true; return }
        syncRunning = true
        syncState = .syncing
        defer { syncRunning = false }
        do {
            if session.expiresAt < Date().addingTimeInterval(60) {
                let renewed = try await Auth.refresh(session)
                // Signed out (or in again) meanwhile: leave that as it is.
                guard self.session?.refreshToken == session.refreshToken else {
                    syncState = .idle
                    return
                }
                session = renewed
                setSession(session)
            }
            let db = REST(session: session)
            let snapshot = data
            let startCount = editCount
            try await Sync.delete(snapshot, as: db)
            var uploadedPhotos: [String] = []
            if snapshot.needsUpload == true {
                uploadedPhotos = try await Sync.upload(snapshot, weddingID: weddingID, as: db)
            }
            var downloaded = try await Sync.download(into: snapshot, weddingID: weddingID, as: db)
            downloaded.changedGiftIDs = nil
            downloaded.changedTaskIDs = nil
            downloaded.changedVendorIDs = nil
            downloaded.changedMoodIDs = nil
            downloaded.changedInviteStyle = nil
            // Fetch photos picked on the other phone first, so they appear with the new data.
            await PhotoStore.download(([downloaded.wedding.remotePhotoURL] + downloaded.events.map(\.remotePhotoURL)).compactMap { $0 })
            downloaded.uploadedPhotos = Array(Set((snapshot.uploadedPhotos ?? []) + uploadedPhotos))
            // Only take the download if nothing changed on the phone meanwhile; otherwise sync again.
            if editCount == startCount {
                change { data in
                    data = downloaded
                    data.synced = SyncedCopy(downloaded)
                    data.needsUpload = false
                    data.deletedEventIDs = nil
                    data.deletedGuestIDs = nil
                    data.deletedRegistryIDs = nil
                    data.deletedLinkIDs = nil
                    data.deletedTaskIDs = nil
                    data.deletedVendorIDs = nil
                }
                removeUnusedPhotos()
            } else {
                if data.remoteWeddingID == weddingID {
                    // What was just sent is what both sides have; only the newer edits are still to go.
                    // (Compared with the snapshot, not the download: website changes stay theirs.)
                    change { $0.synced = SyncedCopy(snapshot) }
                }
                syncAgain = true
            }
            syncState = .idle
            lastSynced = Date()
        } catch SupabaseError.notSignedIn {
            if self.session?.accessToken == session.accessToken { signInEnded = true }
            syncState = .failed(SupabaseError.notSignedIn.errorDescription!)
        } catch {
            syncState = .failed(error.localizedDescription)
        }
        if syncAgain {
            syncAgain = false
            syncRunning = false
            await runSync()
        }
    }
}

private struct GuestRSVPArguments: Encodable, Sendable {
    let code: String
    let event: UUID
    let attending: Bool
    let party_count: Int
    let note: String
}

private struct GuestAskArguments: Encodable, Sendable {
    let code: String
    let question: String
    let event: UUID?
}
