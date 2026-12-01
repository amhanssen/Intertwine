import SwiftUI

// MARK: - Planning tab (couple only; guests never see any of this)

struct PlanningView: View {
    @Environment(AppStore.self) private var store
    @State private var editingTask: PlanTask?
    @State private var editingVendor: Vendor?
    @State private var showsDone = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    ScreenHeader(title: "Planning",
                                 subtitle: "Your to-do list and vendors. Only the two of you see this.")
                    SyncProblemBanner()
                    todos
                    vendors
                }
                .screenStyle()
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await store.sync() }
            .background(Palette.bgCanvas)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editingTask) { TaskEditor(task: $0) }
            .sheet(item: $editingVendor) { VendorEditor(vendor: $0) }
        }
    }

    private var todos: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            let done = store.tasks.filter(\.done)
            SectionTitle("To-do")
            if !store.tasks.isEmpty {
                Text("\(done.count) of \(store.tasks.count) done\(done.count == store.tasks.count ? " · All done!" : "")")
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.textSecondary)
            }
            QuickAddTask()
            if store.tasks.isEmpty {
                Panel {
                    Text("Not sure where to start?")
                        .font(Typo.headline)
                        .foregroundStyle(Palette.textPrimary)
                    Text("Add the usual wedding to-dos, with dates counted back from your wedding day. You can change or delete any of them.")
                        .font(Typo.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                    Button("Add a starter checklist") {
                        store.saveTasks(Planning.starterTasks(wedding: store.wedding.date))
                    }
                    .buttonStyle(.secondary)
                }
            }
            TaskList(tasks: store.openTasks) { editingTask = $0 }
            if !done.isEmpty {
                DisclosureGroup("Done (\(done.count))", isExpanded: $showsDone) {
                    TaskList(tasks: store.byDue(done)) { editingTask = $0 }
                        .padding(.top, Space.xs)
                }
                .font(Typo.headline)
                .tint(Palette.textPrimary)
            }
        }
    }

    private var vendors: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            SectionTitle("Vendors")
            Text("Phone numbers, emails and notes for everyone you’ve booked, in one place.")
                .font(Typo.subheadline)
                .foregroundStyle(Palette.textSecondary)
            ForEach(store.vendors.sorted { ($0.category, $0.name) < ($1.category, $1.name) }) { vendor in
                VendorCard(vendor: vendor) { editingVendor = vendor }
            }
            Button { editingVendor = Vendor() } label: { Label("Add a vendor", systemImage: "plus") }
                .buttonStyle(.secondary)
        }
    }
}

/// "Vendors & to-dos" on a couple's event page.
struct EventPlanningSection: View {
    @Environment(AppStore.self) private var store
    let eventID: UUID
    @State private var editingTask: PlanTask?
    @State private var editingVendor: Vendor?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            SectionTitle("Vendors & to-dos")
            Text("Only the two of you see this.")
                .font(Typo.footnote)
                .foregroundStyle(Palette.textSecondary)
            ForEach(store.vendors.filter { $0.eventID == eventID }) { vendor in
                VendorCard(vendor: vendor, showsEvent: false) { editingVendor = vendor }
            }
            let mine = store.tasks.filter { $0.eventID == eventID }
            TaskList(tasks: store.byDue(mine.filter { !$0.done }) + store.byDue(mine.filter(\.done)),
                     showsEvent: false) { editingTask = $0 }
            QuickAddTask(eventID: eventID)
            Button { editingVendor = Vendor(eventID: eventID) } label: { Label("Add a vendor", systemImage: "plus") }
                .buttonStyle(.secondary)
        }
        .sheet(item: $editingTask) { TaskEditor(task: $0) }
        .sheet(item: $editingVendor) { VendorEditor(vendor: $0) }
    }
}

// MARK: - To-dos

private struct QuickAddTask: View {
    @Environment(AppStore.self) private var store
    @State private var title = ""
    @State private var due: Date?
    @State private var eventID: UUID?
    /// On an event's own page there's no event to choose.
    private let fixedEvent: UUID?

    init(eventID: UUID? = nil) {
        fixedEvent = eventID
        _eventID = State(initialValue: eventID)
    }

    private var isEmpty: Bool { title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        Panel {
            LabeledField(label: "Add a to-do", text: $title, placeholder: "e.g. Book the florist")
                .submitLabel(.done)
                .onSubmit(add)
            OptionalDateField(label: "Due date (optional)", date: $due, defaultValue: Date(), addTitle: "Add a due date")
            if fixedEvent == nil && !store.data.events.isEmpty { EventField(eventID: $eventID) }
            Button("Add to-do", action: add)
                .buttonStyle(.secondary)
                .disabled(isEmpty)
        }
    }

    private func add() {
        guard !isEmpty else { return }
        store.saveTasks([PlanTask(title: title, due: due, eventID: eventID)])
        title = ""
        due = nil
        eventID = fixedEvent
    }
}

private struct TaskList: View {
    @Environment(AppStore.self) private var store
    let tasks: [PlanTask]
    var showsEvent = true
    let edit: (PlanTask) -> Void

    var body: some View {
        if !tasks.isEmpty {
            RowGroup {
                ForEach(tasks) { task in
                    if task.id != tasks.first?.id { RowDivider() }
                    row(task)
                }
            }
        }
    }

    private func row(_ task: PlanTask) -> some View {
        HStack(spacing: 0) {
            Button {
                var changed = task
                changed.done.toggle()
                store.saveTasks([changed])
            } label: {
                Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(Palette.iconPrimary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.done ? "Mark \(task.title) as not done" : "Mark \(task.title) as done")
            Button { edit(task) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title)
                        .font(Typo.body)
                        .strikethrough(task.done)
                        .foregroundStyle(task.done ? Palette.textSecondary : Palette.textPrimary)
                    if let detail = detail(task) {
                        Text(detail)
                            .font(Typo.footnote)
                            .foregroundStyle(isOverdue(task) ? Palette.textError : Palette.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Space.xs)
        .padding(.vertical, Space.xs)
    }

    private func isOverdue(_ task: PlanTask) -> Bool {
        !task.done && (task.due.map { Planning.daysUntil($0) < 0 } ?? false)
    }

    private func detail(_ task: PlanTask) -> String? {
        let due = task.done ? nil : task.due.map(Planning.dueText)
        let event = showsEvent ? task.eventID.flatMap(store.event)?.name : nil
        let parts = [due, event].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private struct EventField: View {
    @Environment(AppStore.self) private var store
    @Binding var eventID: UUID?

    var body: some View {
        FieldBox(label: "For") {
            Picker("For", selection: $eventID) {
                Text("No event (the whole wedding)").tag(UUID?.none)
                ForEach(store.eventsByDate) { Text($0.name).tag(UUID?.some($0.id)) }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            Spacer(minLength: 0)
        }
    }
}

private struct TaskEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var task: PlanTask

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    LabeledField(label: "To-do", text: $task.title, placeholder: "e.g. Book the florist")
                    OptionalDateField(label: "Due date (optional)", date: $task.due, defaultValue: Date(),
                                      addTitle: "Add a due date")
                    EventField(eventID: $task.eventID)
                    Button("Delete to-do", role: .destructive) {
                        store.deleteTask(task.id)
                        dismiss()
                    }
                    .buttonStyle(.tertiary)
                    .foregroundStyle(Palette.textError)
                }
                .screenStyle()
            }
            .background(Palette.bgCanvas)
            .navigationTitle("Edit to-do")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.saveTasks([task])
                        dismiss()
                    }
                    .disabled(task.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

// MARK: - Vendors

private struct VendorCard: View {
    @Environment(AppStore.self) private var store
    let vendor: Vendor
    var showsEvent = true
    let edit: () -> Void

    var body: some View {
        Panel {
            Button(action: edit) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vendor.name)
                            .font(Typo.headline)
                            .foregroundStyle(Palette.textPrimary)
                        Text(subtitle)
                            .font(Typo.subheadline)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer()
                    Text("Edit")
                        .font(Typo.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit \(vendor.name), \(subtitle)")
            if !vendor.notes.isEmpty {
                Text(vendor.notes)
                    .font(Typo.subheadline)
                    .foregroundStyle(Palette.textPrimary)
            }
            if vendor.callURL != nil || vendor.emailURL != nil || vendor.websiteURL != nil {
                HStack(spacing: Space.xs) {
                    action("Call", "phone", vendor.callURL)
                    action("Text", "message", vendor.textURL)
                    action("Email", "envelope", vendor.emailURL)
                    action("Website", "safari", vendor.websiteURL)
                }
            }
        }
    }

    private var subtitle: String {
        [vendor.category, vendor.contactName, showsEvent ? vendor.eventID.flatMap(store.event)?.name ?? "" : ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder private func action(_ title: String, _ icon: String, _ url: URL?) -> some View {
        if let url {
            Link(destination: url) {
                VStack(spacing: 4) {
                    Image(systemName: icon)
                    Text(title).font(Typo.footnote)
                }
                .foregroundStyle(Palette.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Palette.bgAccentSubtle, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            }
        }
    }
}

private struct VendorEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var vendor: Vendor
    @State private var confirmingDelete = false
    private let isNew: Bool

    init(vendor: Vendor) {
        isNew = vendor.name.isEmpty
        var start = vendor
        if isNew { start.category = Planning.vendorTypes[0] }
        _vendor = State(initialValue: start)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    FieldBox(label: "Type") {
                        Picker("Type", selection: $vendor.category) {
                            ForEach(Planning.vendorTypes, id: \.self) { Text($0).tag($0) }
                            if !Planning.vendorTypes.contains(vendor.category) {
                                Text(vendor.category.isEmpty ? "None" : vendor.category).tag(vendor.category)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        Spacer(minLength: 0)
                    }
                    LabeledField(label: "Business name", text: $vendor.name, placeholder: "e.g. Willow & Fern Flowers")
                    EventField(eventID: $vendor.eventID)
                    LabeledField(label: "Contact person (optional)", text: $vendor.contactName, placeholder: "Who you talk to")
                    LabeledField(label: "Phone (optional)", text: $vendor.phone, placeholder: "(617) 555-0123")
                        .keyboardType(.phonePad)
                    LabeledField(label: "Email (optional)", text: $vendor.email, placeholder: "name@email.com")
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    LabeledField(label: "Website (optional)", text: $vendor.website, placeholder: "https://")
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    LabeledField(label: "Notes (optional)", text: $vendor.notes,
                                 placeholder: "Price, deposit, arrival time…", multiline: true)
                    if !isNew {
                        Button("Remove vendor", role: .destructive) { confirmingDelete = true }
                            .buttonStyle(.tertiary)
                            .foregroundStyle(Palette.textError)
                            .confirmationDialog("Remove this vendor and their details?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                                Button("Remove", role: .destructive) {
                                    store.deleteVendor(vendor.id)
                                    dismiss()
                                }
                            }
                    }
                }
                .screenStyle()
            }
            .background(Palette.bgCanvas)
            .navigationTitle(isNew ? "Add a vendor" : vendor.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Save") {
                        store.saveVendor(vendor)
                        dismiss()
                    }
                    .disabled(vendor.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
