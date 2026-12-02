import SwiftUI

/// The heading font for the couple's names on the invite card. The website uses Elido, Alegreya
/// and Cormorant Garamond; the app uses its bundled Alegreya Sans and the closest fonts built into iOS.
extension InviteStyle {
    func heading(_ size: CGFloat) -> Font {
        switch self {
        case .classic: Font(Typo.uiHeading(Typo.headingBold, size, .largeTitle))
        case .garden: .system(size: size, weight: .bold, design: .serif)
        case .blush: .custom("Baskerville-SemiBoldItalic", fixedSize: size)
        }
    }
}

/// The invite card: 4 by 5, like the website's (1080 × 1350 when saved as a picture).
struct InviteCardView: View {
    let style: InviteStyle
    let wedding: Wedding
    /// First name for "Dear …,". Nil leaves the line out.
    var guestName: String? = nil

    static let size = CGSize(width: 360, height: 450)

    var body: some View {
        VStack(spacing: 0) {
            picture
                .padding(.top, style == .garden ? 40 : 46)
            Spacer(minLength: 16)
            words
            Spacer(minLength: 8)
            Text("RSVP and every detail at your personal link")
                .font(.system(size: 9.5))
                .foregroundStyle(style.muted)
                .padding(.bottom, 30)
        }
        .padding(.horizontal, 40)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(style.background)
        .overlay { frame }
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder private var frame: some View {
        switch style {
        case .classic:
            ZStack {
                Rectangle().strokeBorder(style.accent, lineWidth: 1.4).padding(13)
                Rectangle().strokeBorder(style.accent, lineWidth: 0.5).padding(19)
            }
        case .garden:
            RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(style.accent, lineWidth: 1).padding(15)
        case .blush:
            ZStack {
                Rectangle().strokeBorder(style.accent, lineWidth: 0.7).padding(16)
                GeometryReader { box in
                    ForEach(0..<4) { corner in
                        Rectangle()
                            .fill(style.accent)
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
            switch style {
            case .classic:
                positioned.frame(width: 268, height: 172)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            case .garden:
                positioned.frame(width: 180, height: 194).clipShape(ArchShape())
            case .blush:
                positioned.frame(width: 160, height: 160).clipShape(Circle())
            }
        } else {
            Image("Monogram")
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .frame(width: 140)
                .foregroundStyle(style.accent)
                .padding(.top, 20)
        }
    }

    private var words: some View {
        VStack(spacing: 6) {
            if let guestName, !guestName.isEmpty {
                Text("Dear \(guestName),")
                    .font(.system(size: 12))
                    .foregroundStyle(style.muted)
                    .padding(.bottom, 4)
            }
            Text("YOU’RE INVITED TO THE WEDDING OF")
                .font(.system(size: 10))
                .tracking(1.3)
                .foregroundStyle(style.accent)
            Text(wedding.coupleNames)
                .font(style.heading(34))
                .foregroundStyle(style.text)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(.vertical, 4)
            Text(wedding.date.formatted(.dateTime.weekday(.wide).month(.wide).day().year()))
                .font(.system(size: 12.5))
                .foregroundStyle(style.text)
            if !wedding.venue.isEmpty {
                Text(wedding.venue)
                    .font(.system(size: 11.5))
                    .foregroundStyle(style.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .multilineTextAlignment(.center)
    }

    /// The card as a picture to send (1080 × 1350).
    @MainActor
    static func image(style: InviteStyle, wedding: Wedding, guestName: String?) -> UIImage? {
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

struct InviteDesignView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let chosen = InviteStyle(store.wedding.inviteStyle)
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                ScreenHeader(title: "Invite design",
                             subtitle: "Pick the look of your guests’ invite pages and of the invite card you send them.")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Space.md) {
                        ForEach(InviteStyle.allCases) { style in
                            choice(style, chosen: style == chosen)
                        }
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 2)
                }
                VStack(alignment: .leading, spacing: Space.xs) {
                    SectionTitle("Your invite card")
                    Text("Send it with each guest’s link from their page in Guests. It shows their name, so it feels personal.")
                        .font(Typo.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                    InviteCardView(style: chosen, wedding: store.wedding,
                                   guestName: store.data.guests.first.map(firstName) ?? "Rosa")
                        .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                        .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Preview of your invite card in the \(chosen.name) design")
                }
                Text("More designs are coming.")
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.textTertiary)
                    .frame(maxWidth: .infinity)
            }
            .screenStyle()
        }
        .background(Palette.bgCanvas)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func choice(_ style: InviteStyle, chosen: Bool) -> some View {
        Button {
            store.setInviteStyle(style)
        } label: {
            VStack(alignment: .leading, spacing: Space.xs) {
                InviteCardView(style: style, wedding: store.wedding)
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
                    Text(style.name).font(Typo.headline).foregroundStyle(Palette.textPrimary)
                    if chosen {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.iconPrimary)
                    }
                }
                Text(style.blurb)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: InviteCardView.size.width * 0.42 + 8, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(style.name). \(style.blurb)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

func firstName(_ guest: Guest) -> String {
    guest.name.components(separatedBy: " ").first ?? guest.name
}
