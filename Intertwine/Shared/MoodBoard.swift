import PhotosUI
import SwiftUI

/// One mood board photo: a file on this phone, or one from the web.
struct MoodPhoto: View {
    let photo: String
    var height: CGFloat = 110

    var body: some View {
        RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
            .fill(Palette.bgAccentSubtle)
            .frame(height: height)
            .overlay {
                if Mood.isWeb(photo) {
                    AsyncImage(url: URL(string: photo)) { $0.resizable().scaledToFill() } placeholder: { ProgressView() }
                } else if let image = PhotoStore.image(named: photo) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .contentShape(Rectangle())
    }
}

private let moodColumns = Array(repeating: GridItem(.flexible(), spacing: Space.xs), count: 3)

/// The finished board, as guests see it under the dress code.
struct MoodBoardView: View {
    let event: WeddingEvent
    var linksEnabled = true

    var body: some View {
        let photos = event.moodPhotos ?? [], link = event.moodLink ?? ""
        if !photos.isEmpty {
            LazyVGrid(columns: moodColumns, spacing: Space.xs) {
                ForEach(photos, id: \.self) { MoodPhoto(photo: $0) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Mood board with \(photos.count) \(Format.noun(photos.count, "photo"))")
        }
        if let url = Mood.webURL(link) {
            Link(destination: url) {
                Label(Mood.buttonTitle(link), systemImage: "arrow.up.right")
                    .font(Typo.headline)
                    .foregroundStyle(Palette.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .disabled(!linksEnabled)
        }
    }
}

/// Step 3 of the event form: photos, ready-made boards, the quiz and a Pinterest link.
struct MoodBoardEditor: View {
    @Binding var event: WeddingEvent
    /// True while picked photos are still being saved.
    @Binding var loading: Bool
    @State private var picked: [PhotosPickerItem] = []
    @State private var showsQuiz = false
    @State private var user = ""
    @State private var board = ""

    private var photos: [String] { event.moodPhotos ?? [] }
    private var link: Binding<String> {
        Binding { event.moodLink ?? "" } set: { event.moodLink = $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionTitle("Mood board (optional)")
            Text("Show guests the look you have in mind. Add up to \(Mood.maxPhotos) photos, or start from a ready-made board.")
                .font(Typo.subheadline)
                .foregroundStyle(Palette.textSecondary)
            if !photos.isEmpty {
                LazyVGrid(columns: moodColumns, spacing: Space.xs) {
                    ForEach(photos, id: \.self) { photo in
                        MoodPhoto(photo: photo)
                            .overlay(alignment: .topTrailing) { removeButton(photo) }
                    }
                }
            }
            if photos.count < Mood.maxPhotos {
                PhotosPicker(selection: $picked, maxSelectionCount: Mood.maxPhotos - photos.count, matching: .images) {
                    Label("Add photos", systemImage: "plus")
                        .font(Typo.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .disabled(loading)
            }
            if loading { ProgressView("Adding photos…").font(Typo.footnote) }
            readyMade
            pinterest
        }
        .sheet(isPresented: $showsQuiz) {
            MoodQuizSheet { event.moodPhotos = Mood.photos(photos, using: $0) }
        }
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            loading = true
            Task {
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self), let name = PhotoStore.save(data),
                       photos.count < Mood.maxPhotos {
                        event.moodPhotos = photos + [name]
                    }
                }
                picked = []
                loading = false
            }
        }
    }

    private func removeButton(_ photo: String) -> some View {
        Button { event.moodPhotos = photos.filter { $0 != photo } } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 22))
                .symbolRenderingMode(.palette)
                .foregroundStyle(Palette.iconPrimary, Palette.bgSurface)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove photo")
    }

    private var readyMade: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("Ready-made boards")
                .font(Typo.footnote)
                .foregroundStyle(Palette.textSecondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.xs) {
                    ForEach(Mood.styles) { style in
                        Button { event.moodPhotos = Mood.photos(photos, using: style) } label: {
                            VStack(spacing: 4) {
                                MoodPhoto(photo: style.photos[0], height: 90).frame(width: 110)
                                Text(style.name)
                                    .font(Typo.footnote)
                                    .foregroundStyle(Palette.textPrimary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Button("Not sure? Take a 3-question quiz") { showsQuiz = true }
                .buttonStyle(.secondary)
        }
    }

    @ViewBuilder private var pinterest: some View {
        LabeledField(label: "Pinterest board (optional)", text: link, placeholder: "Paste your board’s link",
                     error: !link.wrappedValue.isEmpty && Mood.webURL(Mood.boardLink(link.wrappedValue)) == nil
                        ? "That doesn’t look like a web address." : nil)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        DisclosureGroup("No link? Use your username and board name") {
            VStack(alignment: .leading, spacing: Space.sm) {
                LabeledField(label: "Pinterest username", text: $user, placeholder: "e.g. miaandryan")
                LabeledField(label: "Board name", text: $board, placeholder: "e.g. Our Wedding")
                Button("Use this board") { event.moodLink = Mood.boardFromName(user: user, board: board) }
                    .buttonStyle(.secondary)
                    .disabled(Mood.boardFromName(user: user, board: board).isEmpty)
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(.top, Space.xs)
        }
        .font(Typo.subheadline)
        .tint(Palette.textPrimary)
        if let url = Mood.webURL(Mood.boardLink(link.wrappedValue)) {
            Link("Open the link to check it’s your board", destination: url)
                .font(Typo.footnote)
        }
    }
}

private struct MoodQuizSheet: View {
    @Environment(\.dismiss) private var dismiss
    let use: (Mood.Style) -> Void
    @State private var answers: [Mood.Choice] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.md) {
                    if answers.count < Mood.quiz.count {
                        question(Mood.quiz[answers.count])
                    } else {
                        result(Mood.result(answers))
                    }
                }
                .screenStyle()
            }
            .background(Palette.bgCanvas)
            .navigationTitle("Find your style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                if !answers.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) { Button("Back") { answers.removeLast() } }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder private func question(_ q: (question: String, choices: [Mood.Choice])) -> some View {
        Text("Question \(answers.count + 1) of \(Mood.quiz.count)")
            .font(Typo.footnote)
            .foregroundStyle(Palette.textSecondary)
        SectionTitle(q.question)
        ForEach(q.choices, id: \.self) { choice in
            Button(choice.label) { answers.append(choice) }
                .buttonStyle(.secondary)
        }
    }

    @ViewBuilder private func result(_ style: Mood.Style) -> some View {
        SectionTitle("Your style: \(style.name)")
        HStack(spacing: Space.xs) {
            ForEach(style.photos.prefix(3), id: \.self) { MoodPhoto(photo: $0) }
        }
        Button("Use this board") {
            use(style)
            dismiss()
        }
        .buttonStyle(.primary)
        Button("Start over") { answers = [] }
            .buttonStyle(.tertiary)
    }
}
