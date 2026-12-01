import SwiftUI

/// Settings button (a gear) at the top right of both Home screens.
struct ProfileMenu: View {
    @Environment(AppStore.self) private var store
    @State private var confirmReset = false
    @State private var confirmSignOut = false
    @State private var goingOnline = false
    @State private var deletingAccount = false

    var body: some View {
        Menu {
            if store.role == .couple {
                Button("Switch to guest view", systemImage: "person") { store.switchRole(to: .guest) }
            } else {
                Button("Switch to couple view", systemImage: "heart") { store.switchRole(to: .couple) }
            }
            if store.isSyncing, let email = store.signedInEmail {
                Section("Signed in as \(email)") {
                    Button("Sync now", systemImage: "arrow.triangle.2.circlepath") { Task { await store.sync() } }
                    Button("Sign out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) { confirmSignOut = true }
                    Button("Delete account", systemImage: "trash", role: .destructive) { deletingAccount = true }
                }
            }
            if !store.isDemo && store.data.remoteWeddingID == nil && store.role == .couple {
                Button("Share with guests online", systemImage: "globe") { goingOnline = true }
            }
            Link(destination: Supabase.privacyPolicy) { Label("Privacy policy", systemImage: "hand.raised") }
            Button("Back to start", systemImage: "arrow.uturn.backward") { store.switchRole(to: nil) }
            if store.isDemo {
                Button("Reset demo data", systemImage: "arrow.counterclockwise", role: .destructive) { confirmReset = true }
            }
        } label: {
            SettingsIcon()
                .foregroundStyle(Palette.textSecondary)
                .frame(width: 44, height: 44)
                .background(Palette.bgAccentSubtle, in: Circle())
        }
        .accessibilityLabel("Settings")
        .sheet(isPresented: $goingOnline) { GoOnlineSheet() }
        .sheet(isPresented: $deletingAccount) { DeleteAccountSheet() }
        .signOutDialog(isPresented: $confirmSignOut)
        .confirmationDialog("Reset the demo?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset demo data", role: .destructive) { store.resetDemo() }
        } message: {
            Text("This puts back Mia & Ryan’s sample events, guests and RSVPs.")
        }
    }
}

/// A gear with a heart in the middle.
struct SettingsIcon: View {
    var body: some View {
        ZStack {
            GearOutline()
                .stroke(style: StrokeStyle(lineWidth: 1.7, lineJoin: .round))
            Image(systemName: "heart.fill")
                .font(.system(size: 9.5))
                .offset(y: 0.5)
        }
        .frame(width: 24, height: 24)
    }
}

private struct GearOutline: Shape {
    func path(in rect: CGRect) -> Path {
        let outer = min(rect.width, rect.height) / 2 - 1
        let depth = outer * 0.2
        var path = Path()
        // Eight rounded teeth: the edge swings smoothly between the outer and inner radius.
        for step in 0..<360 {
            let angle = Double(step) * .pi / 180
            let swing = tanh(2.4 * cos(8 * angle)) / tanh(2.4)
            let radius = outer - depth / 2 * (1 - swing)
            let point = CGPoint(x: rect.midX + radius * sin(angle), y: rect.midY - radius * cos(angle))
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// Cover photo, title, date and welcome message at the top of an event.
struct EventHeader: View {
    let event: WeddingEvent

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            CoverPlaceholder(photo: event.coverPhoto, height: 150)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(event.name)
                    .font(Typo.title1)
                    .foregroundStyle(Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(Format.when(event))
                    .font(Typo.headline)
                    .foregroundStyle(Palette.textSecondary)
                if !event.welcomeMessage.isEmpty {
                    Text(event.welcomeMessage)
                        .font(Typo.body)
                        .foregroundStyle(Palette.textPrimary)
                        .padding(.top, Space.xxs)
                }
            }
        }
    }
}

/// "Where" panel with a link to Apple Maps.
struct WherePanel: View {
    let event: WeddingEvent
    var linksEnabled: Bool = true

    var body: some View {
        Panel {
            Text("Where")
                .font(Typo.title3)
                .foregroundStyle(Palette.textPrimary)
            Text(Format.venue(event))
                .font(Typo.body)
                .foregroundStyle(Palette.textPrimary)
            if !event.directions.isEmpty {
                Text(event.directions)
                    .font(Typo.subheadline)
                    .foregroundStyle(Palette.textSecondary)
            }
            if !event.venue.isEmpty, let url = mapsURL {
                Link(destination: url) {
                    Label("Get directions", systemImage: "map")
                }
                .buttonStyle(.tertiary)
                .disabled(!linksEnabled)
            }
        }
    }

    private var mapsURL: URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: event.venue)]
        return components?.url
    }
}

/// Dress code summary panel.
struct DressCodePanel: View {
    let event: WeddingEvent
    var linksEnabled = true

    var body: some View {
        Panel {
            Text("What to wear")
                .font(Typo.title3)
                .foregroundStyle(Palette.textPrimary)
            Text(event.dressCode)
                .font(Typo.body)
                .foregroundStyle(Palette.textPrimary)
            if !event.dressGuidance.isEmpty {
                Text(event.dressGuidance)
                    .font(Typo.subheadline)
                    .foregroundStyle(Palette.textSecondary)
            }
            MoodBoardView(event: event, linksEnabled: linksEnabled)
        }
    }
}

/// Shows "Time not set" style placeholders until a value is chosen (Figma: Text Field, filled state).
struct OptionalDateField: View {
    let label: String
    @Binding var date: Date?
    var components: DatePickerComponents = .date
    let defaultValue: Date
    var addTitle: String = "Add"
    var error: String? = nil
    var clearable: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            FieldBox(label: label) {
                if let value = date {
                    DatePicker(label, selection: Binding(get: { value }, set: { date = $0 }),
                               displayedComponents: components)
                        .labelsHidden()
                    Spacer(minLength: 0)
                    if clearable {
                        Button {
                            date = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Palette.iconInactive)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear \(label)")
                    }
                } else {
                    Button(addTitle) { date = defaultValue }
                        .foregroundStyle(Palette.textSecondary)
                    Spacer(minLength: 0)
                }
            }
            if let error {
                Text(error)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.textError)
            }
        }
    }
}

/// Shown on the couple's Home when the last sync didn't go through.
struct SyncProblemBanner: View {
    @Environment(AppStore.self) private var store
    @State private var signingIn = false

    var body: some View {
        content
            .sheet(isPresented: $signingIn) { SignInAgainSheet() }
    }

    @ViewBuilder
    private var content: some View {
        if case .failed(let message) = store.syncState {
            Panel(background: Palette.bgWarning, bordered: false) {
                Text(message)
                    .font(Typo.subheadline)
                    .foregroundStyle(Palette.textWarning)
                if store.needsSignIn {
                    Button("Sign in again") { signingIn = true }
                        .font(Typo.headline)
                        .foregroundStyle(Palette.textWarning)
                } else {
                    Button("Try again") { Task { await store.sync() } }
                        .font(Typo.headline)
                        .foregroundStyle(Palette.textWarning)
                }
            }
        }
    }
}

/// Signs back in to the same account without taking anything off this phone.
struct SignInAgainSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var working = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    ScreenHeader(title: "Sign in again",
                                 subtitle: "Everything on this phone stays. Changes that haven’t reached the website are sent when you’re back in.")
                    if let known = store.signedInEmail {
                        Text("Signing in as \(known)")
                            .font(Typo.subheadline)
                            .foregroundStyle(Palette.textSecondary)
                    } else {
                        LabeledField(label: "Email", text: $email, placeholder: "mia@example.com")
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .textContentType(.username)
                            .autocorrectionDisabled()
                    }
                    LabeledField(label: "Password", text: $password, secure: true)
                        .textContentType(.password)
                    if let message {
                        Panel(background: Palette.bgWarning, bordered: false) {
                            Text(message)
                                .font(Typo.subheadline)
                                .foregroundStyle(Palette.textWarning)
                        }
                    }
                }
                .screenStyle()
            }
            .background(Palette.bgCanvas)
            .pinnedFooter {
                Button(working ? "Signing in…" : "Sign in") { Task { await signIn() } }
                    .buttonStyle(.primary)
                    .disabled(password.isEmpty || working || (store.signedInEmail == nil && !email.contains("@")))
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(working) }
            }
        }
        .interactiveDismissDisabled(working)
    }

    private func signIn() async {
        working = true
        defer { working = false }
        message = nil
        do {
            try await store.signInAgain(email: email.trimmingCharacters(in: .whitespaces), password: password)
            dismiss()
        } catch SupabaseError.offline {
            message = "You’re offline. Connect to the internet and try again. Everything is still on this phone."
        } catch {
            message = error.localizedDescription
        }
    }
}

/// Asks before signing out, and warns when that would lose changes the website doesn't have.
struct SignOutDialog: ViewModifier {
    @Environment(AppStore.self) private var store
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        let unsynced = store.hasUnsyncedChanges
        content.alert(unsynced ? "Some changes are only on this phone" : "Sign out?",
                      isPresented: $isPresented) {
            if unsynced, !store.needsSignIn {
                Button("Sync now") { Task { await store.sync() } }
            }
            Button(unsynced ? "Sign out and lose them" : "Sign out", role: .destructive) { store.signOut() }
            Button("Cancel", role: .cancel) {}
        } message: {
            if unsynced {
                Text(store.needsSignIn
                     ? "They haven’t reached the website. Signing out erases them. To keep them, cancel and use “Sign in again” on Home."
                     : "They haven’t reached the website. Signing out erases them. To keep them, sync first.")
            } else {
                Text("Your wedding stays saved in your account. Sign in again to open it on this phone.")
            }
        }
    }
}

extension View {
    func signOutDialog(isPresented: Binding<Bool>) -> some View {
        modifier(SignOutDialog(isPresented: isPresented))
    }
}

/// For a wedding set up on this phone only: create an account (or sign in) and put the
/// wedding online, so guests can open it on the website.
struct GoOnlineSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var hasAccount = false
    @State private var email = ""
    @State private var password = ""
    @State private var working = false
    @State private var waitingForConfirmation = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    ScreenHeader(title: "Share with guests online",
                                 subtitle: "Make an account so guests can see \(store.wedding.coupleNames)’s events and RSVP on the wedding website. Everything you’ve set up comes with you.")
                    Picker("Account", selection: $hasAccount) {
                        Text("New account").tag(false)
                        Text("I have an account").tag(true)
                    }
                    .pickerStyle(.segmented)
                    LabeledField(label: "Email", text: $email, placeholder: "mia@example.com")
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .textContentType(.username)
                        .autocorrectionDisabled()
                    LabeledField(label: "Password", text: $password, placeholder: hasAccount ? "" : "At least 8 characters",
                                 helper: hasAccount ? nil : "At least 8 characters", secure: true)
                        .textContentType(hasAccount ? .password : .newPassword)
                    if let message {
                        Panel(background: waitingForConfirmation ? Palette.bgAccentSubtle : Palette.bgWarning, bordered: false) {
                            Text(message)
                                .font(Typo.subheadline)
                                .foregroundStyle(waitingForConfirmation ? Palette.textPrimary : Palette.textWarning)
                        }
                    }
                    PrivacyLink()
                }
                .screenStyle()
            }
            .background(Palette.bgCanvas)
            .pinnedFooter {
                Button(buttonTitle) { Task { await go() } }
                    .buttonStyle(.primary)
                    .disabled(!email.contains("@") || password.count < (hasAccount ? 1 : 8) || working)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private var buttonTitle: String {
        if working { return "One moment…" }
        if waitingForConfirmation { return "I’ve confirmed my email" }
        return hasAccount ? "Sign in and share" : "Create account and share"
    }

    private func go() async {
        working = true
        defer { working = false }
        let address = email.trimmingCharacters(in: .whitespaces)
        do {
            if hasAccount || waitingForConfirmation {
                // Signing in would replace this phone's wedding with the account's, if it has one,
                // so sign in without loading it: this wedding is the one going online.
                try await store.signInKeepingWedding(email: address, password: password)
            } else {
                try await store.createAccount(email: address, password: password)
            }
            store.moveWeddingOnline()
            dismiss()
        } catch SupabaseError.needsEmailConfirmation {
            waitingForConfirmation = true
            message = "We sent a link to \(address). Open it, then come back and tap “I’ve confirmed my email”."
        } catch {
            message = error.localizedDescription
        }
    }
}

/// Explains what deleting the account removes, checks the password and asks once more.
struct DeleteAccountSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var working = false
    @State private var confirming = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.lg) {
                    ScreenHeader(title: "Delete account",
                                 subtitle: "This deletes \(store.signedInEmail ?? "your account") and everything in it.")
                    Panel(background: Palette.bgWarning, bordered: false) {
                        Text("What gets deleted")
                            .font(Typo.headline)
                        Text("• Your wedding and every event\n• Guests, RSVPs and questions\n• Registry, gifts and thank-you notes\n• To-dos, vendors and photos")
                            .font(Typo.subheadline)
                        Text("Guests’ invite links will stop working. This can’t be undone.")
                            .font(Typo.subheadline)
                    }
                    .foregroundStyle(Palette.textWarning)
                    LabeledField(label: "Password", text: $password,
                                 helper: "Enter your password to show it’s you", secure: true)
                        .textContentType(.password)
                    if let message {
                        Text(message)
                            .font(Typo.subheadline)
                            .foregroundStyle(Palette.textError)
                    }
                }
                .screenStyle()
            }
            .background(Palette.bgCanvas)
            .pinnedFooter {
                Button(working ? "Deleting…" : "Delete account") { confirming = true }
                    .buttonStyle(.primary)
                    .disabled(password.isEmpty || working)
                    .confirmationDialog("Delete your account?", isPresented: $confirming, titleVisibility: .visible) {
                        Button("Delete forever", role: .destructive) { Task { await delete() } }
                    } message: {
                        Text("Your account, wedding and photos will be gone for good.")
                    }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(working)
                }
            }
        }
        .interactiveDismissDisabled(working)
    }

    private func delete() async {
        working = true
        message = nil
        defer { working = false }
        do {
            try await store.deleteAccount(password: password)
            dismiss()
        } catch {
            message = error.localizedDescription
        }
    }
}
