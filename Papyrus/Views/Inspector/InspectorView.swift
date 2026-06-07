import SwiftUI

// MARK: - InspectorView

struct InspectorView: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState
    let paper: Paper

    // Always read live from store so updates reflect immediately
    private var live: Paper { store.allPapers.first { $0.id == paper.id } ?? paper }

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Divider()
            ScrollView {
                Group {
                    switch appState.inspectorTab {
                    case .overview:  OverviewTab(paper: live)
                    case .keywords:  KeywordsTab(paper: live)
                    case .notes:     NotesTab(paper: live)
                    case .related:   RelatedTab(paper: live)
                    case .citations: CitationsTab(paper: live)
                    }
                }
                .padding(12)
            }
            Divider()
            actionBar
        }
        .frame(minWidth: 240)
        .background(Color(NSColor.windowBackgroundColor))
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(AppState.InspectorTab.allCases, id: \.self) { tab in
                    Button { appState.inspectorTab = tab } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 11, weight: appState.inspectorTab == tab ? .semibold : .regular))
                            .foregroundColor(appState.inspectorTab == tab ? .primary : .secondary)
                            .padding(.vertical, 7)
                            .padding(.horizontal, 8)
                    }
                    .buttonStyle(.plain)
                    .background(appState.inspectorTab == tab
                                ? Color.accentColor.opacity(0.12) : Color.clear)
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private var actionBar: some View {
        HStack(spacing: 8) {
            Button { store.toggleRead(live.id) } label: {
                Image(systemName: live.isRead ? "circle" : "checkmark.circle.fill")
                    .foregroundColor(live.isRead ? .secondary : .accentColor)
            }
            .buttonStyle(.borderless)
            .help(live.isRead ? "Mark as Unread" : "Mark as Read")

            Button { store.toggleFlag(live.id) } label: {
                Image(systemName: live.isFlagged ? "flag.fill" : "flag")
                    .foregroundColor(live.isFlagged ? .red : .secondary)
            }
            .buttonStyle(.borderless)
            .help(live.isFlagged ? "Remove Flag" : "Flag")

            Spacer()

            Button { appState.openInReader(live) } label: {
                Image(systemName: "doc.text.magnifyingglass")
            }
            .buttonStyle(.borderless)
            .help("Open in Reader")

            Menu {
                ForEach(CitationStyle.allCases, id: \.self) { style in
                    Button(style.rawValue) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(store.citation(for: live, style: style), forType: .string)
                    }
                }
            } label: {
                Image(systemName: "quote.opening")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 24)
            .help("Copy Citation")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }
}

// MARK: - Empty Detail

struct EmptyDetailView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text")
                .font(.system(size: 48))
                .foregroundColor(Color(NSColor.quaternaryLabelColor))
            Text("Select a paper")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
            Text("Double-click to open in reader")
                .font(.system(size: 12))
                .foregroundColor(Color(NSColor.tertiaryLabelColor))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(NSColor.windowBackgroundColor))
    }
}

// MARK: - Overview Tab

struct OverviewTab: View {
    @EnvironmentObject var store: LibraryStore
    let paper: Paper

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            field("Title") {
                Text(paper.title).font(.system(size: 13, weight: .semibold)).textSelection(.enabled)
            }

            field("Authors") {
                VStack(alignment: .leading, spacing: 2) {
                    if paper.authors.isEmpty {
                        Text("—").foregroundColor(.secondary).font(.system(size: 12))
                    } else {
                        ForEach(paper.authors) { a in
                            Text(a.displayName).font(.system(size: 12))
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: 16) {
                field("Journal") {
                    Text(paper.journal ?? "—")
                        .font(.system(size: 12)).italic()
                        .foregroundColor(paper.journal == nil ? .secondary : .primary)
                        .textSelection(.enabled)
                }
                field("Year") {
                    Text(paper.year.map { String($0) } ?? "—")
                        .font(.system(size: 12))
                        .foregroundColor(paper.year == nil ? .secondary : .primary)
                }
            }

            HStack(alignment: .top, spacing: 12) {
                field("Volume") { metaText(paper.volume) }
                field("Issue")  { metaText(paper.issue) }
                field("Pages")  { metaText(paper.pages) }
            }

            if let doi = paper.doi {
                field("DOI") {
                    Link(doi, destination: URL(string: "https://doi.org/\(doi)") ?? URL(string: "https://doi.org")!)
                        .font(.system(size: 11)).lineLimit(1)
                }
            }

            field("Citekey") {
                HStack(spacing: 6) {
                    Text(paper.citeKey.isEmpty ? "—" : paper.citeKey)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.accentColor)
                    if !paper.citeKey.isEmpty {
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString("{\(paper.citeKey)}", forType: .string)
                        } label: {
                            Image(systemName: "doc.on.doc").font(.system(size: 10))
                        }
                        .buttonStyle(.borderless)
                        .foregroundColor(.secondary)
                    }
                }
            }

            field("Rating") {
                StarRating(rating: paper.rating, size: 13, interactive: true) { r in
                    store.setRating(paper.id, rating: r)
                }
            }

            field("Label") { colorLabelPicker }

            if let abstract = paper.abstract, !abstract.isEmpty {
                field("Abstract") {
                    Text(abstract)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(6)
                        .textSelection(.enabled)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(Color(NSColor.tertiaryLabelColor))
                .kerning(0.5)
            content()
        }
    }

    private func metaText(_ value: String?) -> some View {
        Text(value ?? "—")
            .font(.system(size: 12))
            .foregroundColor(value == nil ? .secondary : .primary)
    }

    private var colorLabelPicker: some View {
        HStack(spacing: 6) {
            ForEach(PaperColor.allCases, id: \.self) { c in
                Circle()
                    .fill(c.color ?? Color(NSColor.quaternaryLabelColor))
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(Color.primary.opacity(0.35),
                                            lineWidth: paper.colorLabel == c ? 2 : 0).padding(-2))
                    .onTapGesture { store.setColorLabel(paper.id, color: c) }
            }
        }
    }
}

// MARK: - Keywords Tab

struct KeywordsTab: View {
    @EnvironmentObject var store: LibraryStore
    let paper: Paper
    @State private var newKeyword = ""
    @State private var newTag = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            chipSection("Keywords", items: paper.keywords, color: .blue,
                        onRemove: { kw in
                            var p = paper; p.keywords.removeAll { $0 == kw }; store.updatePaper(p)
                        },
                        newItem: $newKeyword,
                        placeholder: "Add keyword…") {
                var p = paper
                let kw = newKeyword.trimmingCharacters(in: .whitespaces)
                guard !kw.isEmpty else { return }
                if !p.keywords.contains(kw) { p.keywords.append(kw) }
                store.updatePaper(p)
                newKeyword = ""
            }

            Divider()

            chipSection("Tags", items: paper.tags, color: .purple,
                        onRemove: { tag in
                            var p = paper; p.tags.removeAll { $0 == tag }; store.updatePaper(p)
                        },
                        newItem: $newTag,
                        placeholder: "Add tag…") {
                var p = paper
                let tag = newTag.trimmingCharacters(in: .whitespaces)
                guard !tag.isEmpty else { return }
                if !p.tags.contains(tag) { p.tags.append(tag) }
                store.updatePaper(p)
                newTag = ""
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chipSection(
        _ heading: String,
        items: [String],
        color: Color,
        onRemove: @escaping (String) -> Void,
        newItem: Binding<String>,
        placeholder: String,
        onAdd: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(heading.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(Color(NSColor.tertiaryLabelColor))
                .kerning(0.5)
            FlowLayout(spacing: 4) {
                ForEach(items, id: \.self) { item in
                    TagChip(text: item, color: color) { onRemove(item) }
                }
            }
            HStack {
                TextField(placeholder, text: newItem)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .onSubmit { onAdd() }
                Button("Add", action: onAdd)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(newItem.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

// MARK: - Notes Tab

struct NotesTab: View {
    @EnvironmentObject var store: LibraryStore
    let paper: Paper
    @State private var draft = ""
    @State private var editing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("NOTES")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(Color(NSColor.tertiaryLabelColor))
                    .kerning(0.5)
                Spacer()
                if editing {
                    Button("Done") {
                        var p = paper; p.notes = draft; store.updatePaper(p); editing = false
                    }
                    .buttonStyle(.bordered).controlSize(.small)
                } else {
                    Button("Edit") { draft = paper.notes; editing = true }
                        .buttonStyle(.borderless).foregroundColor(.accentColor)
                }
            }

            if editing {
                TextEditor(text: $draft)
                    .font(.system(size: 12))
                    .frame(minHeight: 180)
                    .scrollContentBackground(.hidden)
                    .background(Color(NSColor.textBackgroundColor))
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.accentColor.opacity(0.4)))
            } else if paper.notes.isEmpty {
                Text("No notes yet. Click Edit to add notes.")
                    .font(.system(size: 12))
                    .foregroundColor(Color(NSColor.tertiaryLabelColor))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 24)
            } else {
                Text(paper.notes)
                    .font(.system(size: 12))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Related Tab

struct RelatedTab: View {
    @EnvironmentObject var store: LibraryStore
    let paper: Paper

    private var related: [Paper] {
        let kws = Set(paper.keywords.map { $0.lowercased() })
        return store.allPapers
            .filter { $0.id != paper.id }
            .compactMap { p -> (Paper, Int)? in
                let shared   = Set(p.keywords.map { $0.lowercased() }).intersection(kws).count
                let sameJ    = p.journal == paper.journal && paper.journal != nil ? 1 : 0
                let sameAuth = p.authors.contains(where: { pa in paper.authors.contains { $0.lastName == pa.lastName } }) ? 1 : 0
                let score = shared + sameJ + sameAuth
                return score > 0 ? (p, score) : nil
            }
            .sorted { $0.1 > $1.1 }
            .prefix(8)
            .map { $0.0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("RELATED PAPERS")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(Color(NSColor.tertiaryLabelColor))
                .kerning(0.5)

            if related.isEmpty {
                Text("No related papers in your library.")
                    .font(.system(size: 12)).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center).padding(.top, 20)
            } else {
                ForEach(related) { p in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.title)
                            .font(.system(size: 12, weight: p.isRead ? .regular : .semibold))
                            .lineLimit(2)
                        Text(p.authorsString)
                            .font(.system(size: 11)).foregroundColor(.secondary).lineLimit(1)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .onTapGesture { store.focusedPaper = p }
                    Divider()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Citations Tab

struct CitationsTab: View {
    @EnvironmentObject var store: LibraryStore
    let paper: Paper
    @State private var style: CitationStyle = .apa

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Style", selection: $style) {
                ForEach(CitationStyle.allCases, id: \.self) { s in
                    Text(s.rawValue).tag(s)
                }
            }
            .labelsHidden()

            let cit = store.citation(for: paper, style: style)

            Text(cit)
                .font(.system(size: 12))
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(NSColor.textBackgroundColor))
                .cornerRadius(6)

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(cit, forType: .string)
            } label: {
                Label("Copy to Clipboard", systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Tag Chip

struct TagChip: View {
    let text: String
    let color: Color
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 3) {
            Text(text).font(.system(size: 11))
            Button { onRemove() } label: {
                Image(systemName: "xmark").font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(.plain)
            .foregroundColor(color.opacity(0.7))
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(color.opacity(0.12))
        .foregroundColor(color)
        .clipShape(Capsule())
    }
}

// MARK: - Flow Layout

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 200
        var height: CGFloat = 0
        var x: CGFloat = 0
        var rowH: CGFloat = 0
        for sv in subviews {
            let s = sv.sizeThatFits(.unspecified)
            if x + s.width > width && x > 0 { height += rowH + spacing; x = 0; rowH = 0 }
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
        return CGSize(width: width, height: height + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowH: CGFloat = 0
        for sv in subviews {
            let s = sv.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX && x > bounds.minX { y += rowH + spacing; x = bounds.minX; rowH = 0 }
            sv.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}
