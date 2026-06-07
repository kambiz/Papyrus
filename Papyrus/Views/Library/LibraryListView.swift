import SwiftUI

// MARK: - LibraryListView

struct LibraryListView: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            switch store.displayMode {
            case .list:     PaperListView()
            case .grid:     PaperGridView()
            case .metadata: PaperTableView()
            }
        }
        .navigationTitle(store.selectedCollection?.name ?? "All Papers")
        .navigationSubtitle("\(store.visiblePapers.count) paper\(store.visiblePapers.count == 1 ? "" : "s")")
    }
}

// MARK: - List View

struct PaperListView: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(store.visiblePapers) { paper in
                    PaperListRow(paper: paper)
                        .background(rowBG(paper))
                        .contentShape(Rectangle())
                        .onTapGesture { select(paper) }
                        .gesture(TapGesture(count: 2).onEnded { appState.openInReader(paper) })
                        .contextMenu { paperMenu(paper) }
                    Divider().padding(.leading, 32)
                }
            }
        }
        .background(Color(NSColor.controlBackgroundColor))
    }

    private func rowBG(_ paper: Paper) -> Color {
        store.focusedPaper?.id == paper.id ? Color.accentColor.opacity(0.15) : .clear
    }

    private func select(_ paper: Paper) {
        store.focusedPaper = paper
        store.selectedPaperIDs = [paper.id]
        if appState.navigationMode == .reader { appState.openInReader(paper) }
    }

    @ViewBuilder
    private func paperMenu(_ paper: Paper) -> some View {
        Button(paper.isRead ? "Mark as Unread" : "Mark as Read") { store.toggleRead(paper.id) }
        Button(paper.isFlagged ? "Unflag" : "Flag")              { store.toggleFlag(paper.id) }
        Divider()
        Menu("Rating") {
            ForEach(0...5, id: \.self) { r in
                Button(r == 0 ? "None" : String(repeating: "★", count: r)) { store.setRating(paper.id, rating: r) }
            }
        }
        Menu("Color Label") {
            ForEach(PaperColor.allCases, id: \.self) { c in
                Button(c.label) { store.setColorLabel(paper.id, color: c) }
            }
        }
        Divider()
        Button("Open in Reader") { appState.openInReader(paper) }
        Button("Copy Citation (APA)") { copy(paper, .apa) }
        Button("Copy BibTeX")         { copy(paper, .bibtex) }
        Divider()
        Button("Move to Trash", role: .destructive) { store.deletePapers([paper.id]) }
    }

    private func copy(_ paper: Paper, _ style: CitationStyle) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(store.citation(for: paper, style: style), forType: .string)
    }
}

// MARK: - List Row

struct PaperListRow: View {
    let paper: Paper

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Color label strip
            RoundedRectangle(cornerRadius: 2)
                .fill(paper.colorLabel.color ?? Color.clear)
                .frame(width: 3)
                .padding(.vertical, 4)

            // Unread dot
            Circle()
                .fill(paper.isRead ? Color.clear : Color.accentColor)
                .frame(width: 8, height: 8)
                .padding(.top, 5)

            // Content
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(paper.title)
                        .font(.system(size: 13, weight: paper.isRead ? .regular : .semibold))
                        .lineLimit(2)
                    Spacer()
                    if paper.isFlagged {
                        Image(systemName: "flag.fill").font(.system(size: 10)).foregroundColor(.red)
                    }
                    if paper.hasPDF {
                        Image(systemName: "doc.fill").font(.system(size: 10)).foregroundColor(.secondary)
                    }
                }

                Text(paper.authorsString)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if let j = paper.journal {
                        Text(j).italic().lineLimit(1)
                    }
                    if let y = paper.year {
                        Text(String(y))
                    }
                    Spacer()
                    StarRating(rating: paper.rating, size: 10, interactive: false) { _ in }
                }
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
    }
}

// MARK: - Grid View

struct PaperGridView: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState

    let columns = [GridItem(.adaptive(minimum: 140, maximum: 175), spacing: 12)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(store.visiblePapers) { paper in
                    PaperGridCell(paper: paper)
                        .onTapGesture {
                            store.focusedPaper = paper
                            store.selectedPaperIDs = [paper.id]
                        }
                        .gesture(TapGesture(count: 2).onEnded { appState.openInReader(paper) })
                }
            }
            .padding(12)
        }
        .background(Color(NSColor.controlBackgroundColor))
    }
}

struct PaperGridCell: View {
    let paper: Paper
    @EnvironmentObject var store: LibraryStore

    private var isSelected: Bool {
        store.focusedPaper?.id == paper.id || store.selectedPaperIDs.contains(paper.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(paper.colorLabel.color?.opacity(0.15) ?? Color(NSColor.quaternaryLabelColor).opacity(0.25))
                    .aspectRatio(0.77, contentMode: .fit)
                VStack(spacing: 6) {
                    Image(systemName: paper.hasPDF ? "doc.fill" : "doc")
                        .font(.system(size: 26))
                        .foregroundColor(paper.colorLabel.color ?? .secondary)
                    if let y = paper.year {
                        Text(String(y)).font(.system(size: 10)).foregroundColor(.secondary)
                    }
                }
            }
            .overlay(alignment: .topTrailing) {
                if paper.isFlagged {
                    Image(systemName: "flag.fill")
                        .font(.system(size: 9)).foregroundColor(.red).padding(4)
                }
            }
            .overlay(alignment: .topLeading) {
                if !paper.isRead {
                    Circle().fill(Color.accentColor).frame(width: 8, height: 8).padding(4)
                }
            }

            Text(paper.title)
                .font(.system(size: 11, weight: paper.isRead ? .regular : .semibold))
                .lineLimit(2)

            Text(paper.authorsString)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .lineLimit(1)

            StarRating(rating: paper.rating, size: 9, interactive: false) { _ in }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor.opacity(0.12) : Color(NSColor.windowBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor.opacity(0.5) : Color.clear, lineWidth: 1.5)
        )
    }
}

// MARK: - Table View

struct PaperTableView: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState

    var body: some View {
        Table(store.visiblePapers, selection: $store.selectedPaperIDs) {
            TableColumn("") { paper in
                HStack(spacing: 2) {
                    Circle()
                        .fill(paper.isRead ? Color.clear : Color.accentColor)
                        .frame(width: 7, height: 7)
                    if paper.isFlagged {
                        Image(systemName: "flag.fill")
                            .font(.system(size: 9))
                            .foregroundColor(.red)
                    }
                }
            }
            .width(22)

            TableColumn("Title") { paper in
                Text(paper.title)
                    .font(.system(size: 12, weight: paper.isRead ? .regular : .semibold))
                    .lineLimit(1)
            }
            .width(min: 160, ideal: 250)

            TableColumn("Authors") { paper in
                Text(paper.authorsString)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .width(min: 100, ideal: 150)

            TableColumn("Journal") { paper in
                Text(paper.journal ?? "")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .italic()
                    .lineLimit(1)
            }
            .width(min: 80, ideal: 130)

            TableColumn("Year") { paper in
                Text(paper.year.map { String($0) } ?? "")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            .width(44)

            TableColumn("Rating") { paper in
                StarRating(rating: paper.rating, size: 10, interactive: false) { _ in }
            }
            .width(64)
        }
        .onChange(of: store.selectedPaperIDs) { ids in
            if let first = ids.first,
               let paper = store.allPapers.first(where: { $0.id == first }) {
                store.focusedPaper = paper
            }
        }
    }
}

// MARK: - Star Rating

struct StarRating: View {
    let rating: Int
    let size: CGFloat
    let interactive: Bool
    let onRate: (Int) -> Void

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: star <= rating ? "star.fill" : "star")
                    .font(.system(size: size))
                    .foregroundColor(star <= rating ? .yellow : Color(NSColor.tertiaryLabelColor))
                    .onTapGesture {
                        guard interactive else { return }
                        onRate(star == rating ? 0 : star)
                    }
            }
        }
    }
}
