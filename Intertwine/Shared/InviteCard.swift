import SwiftUI

/// The invite card: 4 by 5, like the website's (1080 × 1350 when saved as a picture).
struct InviteCardView: View {
    let style: InviteLook
    let wedding: Wedding
    /// First name for "Dear …,". Nil leaves the line out.
    var guestName: String? = nil

    static let size = CGSize(width: 360, height: 450)

    var body: some View {
        VStack(spacing: 0) {
            picture
                .padding(.top, style.shape == .arch ? 40 : 46)
            Spacer(minLength: 16)
            words
            Spacer(minLength: 8)
            Text("RSVP and every detail at your personal link")
                .font(.system(size: 9.5))
                .foregroundStyle(style.mutedColor)
                .padding(.bottom, 30)
        }
        .padding(.horizontal, 40)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(style.background)
        .overlay { frame }
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder private var frame: some View {
        switch style.shape {
        case .rect:
            ZStack {
                Rectangle().strokeBorder(style.accentColor, lineWidth: 1.4).padding(13)
                Rectangle().strokeBorder(style.accentColor, lineWidth: 0.5).padding(19)
            }
        case .arch:
            RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(style.accentColor, lineWidth: 1).padding(15)
        case .circle:
            ZStack {
                Rectangle().strokeBorder(style.accentColor, lineWidth: 0.7).padding(16)
                GeometryReader { box in
                    ForEach(0..<4) { corner in
                        Rectangle()
                            .fill(style.accentColor)
                            .frame(width: 6, height: 6)
                            .rotationEffect(.degrees(45))
                            .position(x: corner % 2 == 0 ? 16 : box.size.width - 16,
                                      y: corner < 2 ? 16 : box.size.height - 16)
                    }
                }
            }
        }
    }

    @ViewBuilder private var picture: some View {
        if let photo = wedding.photo {
            let positioned = PositionedPhoto(photo: photo, x: wedding.photoPosition.x, y: wedding.photoPosition.y)
            switch style.shape {
            case .rect:
                positioned.frame(width: 268, height: 172)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            case .arch:
                positioned.frame(width: 180, height: 194).clipShape(ArchShape())
            case .circle:
                positioned.frame(width: 160, height: 160).clipShape(Circle())
            }
        } else {
            Image("Monogram")
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .frame(width: 140)
                .foregroundStyle(style.accentColor)
                .padding(.top, 20)
        }
    }

    private var words: some View {
        VStack(spacing: 6) {
            if let guestName, !guestName.isEmpty {
                Text("Dear \(guestName),")
                    .font(.system(size: 12))
                    .foregroundStyle(style.mutedColor)
                    .padding(.bottom, 4)
            }
            Text("YOU’RE INVITED TO THE WEDDING OF")
                .font(.system(size: 10))
                .tracking(1.3)
                .foregroundStyle(style.accentColor)
            Text(wedding.coupleNames)
                .font(style.heading(34))
                .foregroundStyle(style.textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(.vertical, 4)
            Text(wedding.date.formatted(.dateTime.weekday(.wide).month(.wide).day().year()))
                .font(.system(size: 12.5))
                .foregroundStyle(style.textColor)
            if !wedding.venue.isEmpty {
                Text(wedding.venue)
                    .font(.system(size: 11.5))
                    .foregroundStyle(style.mutedColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .multilineTextAlignment(.center)
    }

    /// The card as a picture to send (1080 × 1350).
    @MainActor
    static func image(style: InviteLook, wedding: Wedding, guestName: String?) -> UIImage? {
        let renderer = ImageRenderer(content: InviteCardView(style: style, wedding: wedding, guestName: guestName))
        renderer.scale = 3
        return renderer.uiImage
    }
}

/// A rectangle with a round top, like a garden arch.
struct ArchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.width / 2
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: CGPoint(x: rect.midX, y: rect.minY + r), radius: r,
                 startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// The card as something to share: the picture, named for the guest.
struct InviteCardImage: Transferable {
    let image: UIImage
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.image.pngData() ?? Data() }
            .suggestedFileName { $0.name }
    }
}

// MARK: - Picking a design (the website's Invite design page)

/// Ready-made designs, or "Make your own". Asking Amanda for a custom design (paid) is only on
/// the couple website, so the app shows no prices or outside payments.
struct InviteDesignView: View {
    @Environment(AppStore.self) private var store
    /// The couple's own design while they change it, until they save. Nil when not editing.
    @State private var draft: InviteCustom?

    private var saved: InviteCustom { store.wedding.inviteCustom ?? .start }
    private var ownChosen: Bool { store.wedding.inviteStyle == "custom" }

    var body: some View {
        let ownLook = InviteLook(custom: draft ?? saved)
        let shown = draft != nil ? ownLook : store.wedding.inviteLook
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                ScreenHeader(title: "Invite design",
                             subtitle: "Pick the look of your guests’ invite pages and of the invite card you send them.")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Space.md) {
                        ForEach(InviteStyle.allCases) { style in
                            tile(style.look, name: style.look.name, blurb: style.look.blurb,
                                 chosen: draft == nil && !ownChosen && InviteStyle(store.wedding.inviteStyle) == style) {
                                draft = nil
                                store.setInviteStyle(style)
                            }
                        }
                        let fresh = store.wedding.inviteCustom == nil && draft == nil
                        tile(ownLook, name: fresh ? "Make your own" : ownLook.name,
                             blurb: fresh ? "Pick your colors, font and photo shape." : ownLook.blurb,
                             chosen: draft != nil || ownChosen) {
                            if draft == nil { draft = saved }
                        }
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 2)
                }
                if draft != nil || ownChosen { editor }
                VStack(alignment: .leading, spacing: Space.xs) {
                    SectionTitle("Your invite card")
                    Text("Send it with each guest’s link from their page in Guests. It shows their name, so it feels personal.")
                        .font(Typo.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                    InviteCardView(style: shown, wedding: store.wedding,
                                   guestName: store.data.guests.first.map(firstName) ?? "Rosa")
                        .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                        .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Preview of your invite card in the \(shown.name) design")
                }
                if let draft, draft != store.wedding.inviteCustom || !ownChosen {
                    Button("Save design") {
                        store.setInviteCustom(draft)
                        self.draft = nil
                    }
                    .buttonStyle(.primary)
                }
            }
            .screenStyle()
        }
        .background(Palette.bgCanvas)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionTitle("Make your own")
            HStack(spacing: Space.md) {
                FieldBox(label: "Background") {
                    ColorPicker("Background color", selection: color(\.bg, InviteCustom.start.bg!), supportsOpacity: false)
                        .labelsHidden()
                    Spacer()
                }
                FieldBox(label: "Accent") {
                    ColorPicker("Accent color", selection: color(\.accent, InviteCustom.start.accent!), supportsOpacity: false)
                        .labelsHidden()
                    Spacer()
                }
            }
            FieldBox(label: "Heading font") {
                Picker("Heading font", selection: choice(\.font, InviteFont.elegant)) {
                    ForEach(InviteFont.allCases) { font in Text(font.name).tag(font) }
                }
                .labelsHidden()
                .tint(Palette.textPrimary)
                Spacer()
            }
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Photo shape").font(Typo.footnote).foregroundStyle(Palette.textSecondary)
                Picker("Photo shape", selection: choice(\.shape, InviteShape.arch)) {
                    ForEach(InviteShape.allCases) { shape in Text(shape.name).tag(shape) }
                }
                .pickerStyle(.segmented)
            }
            Text("If a color would be hard to read, we make it a little darker or lighter for you.")
                .font(Typo.footnote)
                .foregroundStyle(Palette.textTertiary)
        }
        .padding(Space.md)
        .background(Palette.bgSurface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(Palette.borderSubtle)
        }
    }

    /// A change makes it the couple's own design (no longer one Amanda made).
    private func change(_ apply: (inout InviteCustom) -> Void) {
        var custom = draft ?? saved
        apply(&custom)
        custom.by = nil
        custom.name = nil
        draft = custom
    }

    private func color(_ key: WritableKeyPath<InviteCustom, String?>, _ fallback: String) -> Binding<Color> {
        Binding {
            Color(hex: (RGB((draft ?? saved)[keyPath: key]) ?? RGB(fallback)!).hex)
        } set: { picked in
            let value = RGB(picked).string
            guard value != (draft ?? saved)[keyPath: key] else { return }
            change { $0[keyPath: key] = value }
        }
    }

    private func choice<T: RawRepresentable & Hashable>(_ key: WritableKeyPath<InviteCustom, String?>, _ fallback: T)
        -> Binding<T> where T.RawValue == String {
        Binding {
            (draft ?? saved)[keyPath: key].flatMap(T.init(rawValue:)) ?? fallback
        } set: { picked in
            change { $0[keyPath: key] = picked.rawValue }
        }
    }

    private func tile(_ look: InviteLook, name: String, blurb: String, chosen: Bool,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Space.xs) {
                InviteCardView(style: look, wedding: store.wedding)
                    .scaleEffect(0.42, anchor: .topLeading)
                    .frame(width: InviteCardView.size.width * 0.42, height: InviteCardView.size.height * 0.42,
                           alignment: .topLeading)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.sm + 3, style: .continuous)
                            .strokeBorder(chosen ? Palette.borderFocus : .clear, lineWidth: 2)
                            .padding(-4)
                    }
                    .padding(4)
                HStack(spacing: Space.xxs) {
                    Text(name).font(Typo.headline).foregroundStyle(Palette.textPrimary)
                    if chosen {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.iconPrimary)
                    }
                }
                Text(blurb)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: InviteCardView.size.width * 0.42 + 8, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name). \(blurb)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

extension RGB {
    /// A color picked on the phone, as whole numbers.
    init(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        func n(_ v: CGFloat) -> Double { (min(1, max(0, Double(v))) * 255).rounded() }
        self.init(r: n(r), g: n(g), b: n(b))
    }
}

func firstName(_ guest: Guest) -> String {
    guest.name.components(separatedBy: " ").first ?? guest.name
}
