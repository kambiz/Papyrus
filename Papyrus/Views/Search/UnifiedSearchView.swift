import SwiftUI

struct UnifiedSearchView: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState

    @State private var query = ""
    @State private var results: [SearchResult] = []
    @State private var isSearching = false
    @State private var selectedSources: Set<SearchResult.SearchSource> = [.pubMed, .arXiv, .googleScholar]
    @State private var selectedID: String?
    @State private var expandedID: String?

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            Divider()
            sourceBar
            Divider()
            ZStack {
                if isSearching            { searchingView }
                else if query.isEmpty     { promptView }
                else if results.isEmpty   { emptyView }
                else                      { resultsList }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Search")
        .navigationSubtitle(results.isEmpty ? "" : "\(results.count) results")
    }

    // MARK: Search Bar

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundColor(.secondary)
            TextField("Search databases…", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .onSubmit { performSearch() }
            if !query.isEmpty {
                Button { query = ""; results = [] } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            Button("Search") { performSearch() }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: Source Toggles

    private var sourceBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Text("Sources:").font(.system(size: 11)).foregroundColor(.secondary)
                ForEach(SearchResult.SearchSource.allCases, id: \.self) { src in
                    SourceToggle(source: src, isOn: selectedSources.contains(src)) {
                        if selectedSources.contains(src) {
                            if selectedSources.count > 1 { selectedSources.remove(src) }
                        } else {
                            selectedSources.insert(src)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
    }

    // MARK: States

    private var searchingView: some View {
        VStack(spacing: 12) {
            ProgressView().scaleEffect(1.2)
            Text("Searching…").font(.system(size: 13)).foregroundColor(.secondary)
        }
    }

    private var promptView: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 44))
                .foregroundColor(Color(NSColor.quaternaryLabelColor))
            Text("Search Scientific Databases")
                .font(.system(size: 15, weight: .medium))
            Text("Enter a query to search PubMed, arXiv, Google Scholar and more.")
                .font(.system(size: 12)).foregroundColor(.secondary)
                .multilineTextAlignment(.center).padding(.horizontal, 40)
        }
    }

    private var emptyView: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass.circle")
                .font(.system(size: 40))
                .foregroundColor(Color(NSColor.quaternaryLabelColor))
            Text("No results for \"\(query)\"")
                .font(.system(size: 14, weight: .medium))
            Text("Try different keywords or enable more sources.")
                .font(.system(size: 12)).foregroundColor(.secondary)
        }
    }

    private var resultsList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(results) { result in
                    SearchResultRow(
                        result: result,
                        isSelected: selectedID == result.id,
                        isExpanded: expandedID == result.id,
                        inLibrary: store.allPapers.contains { $0.doi == result.doi && result.doi != nil },
                        onSelect:   { selectedID = result.id },
                        onToggleAbstract: {
                            expandedID = expandedID == result.id ? nil : result.id
                        },
                        onAdd: { addToLibrary(result) }
                    )
                    Divider().padding(.leading, 40)
                }
            }
        }
    }

    // MARK: Logic

    private func performSearch() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        isSearching = true
        results = []
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            results = demoResults(for: q)
            isSearching = false
        }
    }

    private func addToLibrary(_ result: SearchResult) {
        var p = Paper(title: result.title, authors: result.authors,
                      journal: result.journal, year: result.year)
        p.doi = result.doi
        p.abstract = result.abstract
        store.addPaper(p)
    }

    private func demoResults(for q: String) -> [SearchResult] {
        let srcs = Array(selectedSources)
        let titles = [
            "Deep Learning for \(q): A Survey",
            "Neural Approaches to \(q)",
            "Advances in \(q) via Transformers",
            "A Critical Review of \(q)",
            "Self-supervised Learning for \(q)",
            "\(q) at Scale: Challenges and Opportunities",
            "Interpretable \(q) via Attention",
            "Efficient \(q) with Sparse Representations",
        ]
        let journals = ["Nature","Science","NeurIPS","ICML","ICLR","ACL","CVPR","EMNLP"]
        let firstNames = ["Alice","Bob","Carol","David","Emma","Frank","Grace","Henry"]
        let lastNames  = ["Smith","Jones","Lee","Chen","Wang","Kim","Patel","Müller"]
        return titles.enumerated().map { i, title in
            SearchResult(
                id: "\(i)-\(q)",
                title: title,
                authors: [
                    Author(firstName: firstNames[i % 8], lastName: lastNames[i % 8]),
                    Author(firstName: "J.",              lastName: lastNames[(i+3) % 8]),
                ],
                journal: journals[i % 8],
                year: 2020 + (i % 5),
                doi: "10.9999/demo.\(i)",
                abstract: "This paper presents novel approaches to \(q.lowercased()) using state-of-the-art techniques, demonstrating improvements across multiple benchmarks.",
                source: srcs[i % srcs.count],
                hasPDF: i % 2 == 0
            )
        }
    }
}

// MARK: - Source Toggle

struct SourceToggle: View {
    let source: SearchResult.SearchSource
    let isOn: Bool
    let onToggle: () -> Void

    var body: some View {
        Button { onToggle() } label: {
            HStack(spacing: 4) {
                Image(systemName: source.icon).font(.system(size: 10))
                Text(source.rawValue).font(.system(size: 11))
            }
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(isOn ? Color.accentColor.opacity(0.15) : Color(NSColor.quaternaryLabelColor).opacity(0.3))
            .foregroundColor(isOn ? .accentColor : .secondary)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Search Result Row

struct SearchResultRow: View {
    let result: SearchResult
    let isSelected: Bool
    let isExpanded: Bool
    let inLibrary: Bool
    let onSelect: () -> Void
    let onToggleAbstract: () -> Void
    let onAdd: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            // Source icon
            Image(systemName: result.source.icon)
                .font(.system(size: 13))
                .foregroundColor(.accentColor)
                .frame(width: 28, height: 28)
                .background(Color.accentColor.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(result.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(isExpanded ? nil : 2)

                Text(result.authors.map { $0.formalName }.joined(separator: ", "))
                    .font(.system(size: 11)).foregroundColor(.secondary).lineLimit(1)

                HStack(spacing: 8) {
                    if let j = result.journal { Text(j).italic() }
                    if let y = result.year    { Text(String(y)) }
                    Text(result.source.rawValue)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Color.accentColor.opacity(0.08))
                        .clipShape(Capsule())
                    if result.hasPDF { Image(systemName: "doc.fill") }
                }
                .font(.system(size: 11)).foregroundColor(.secondary)

                if let abstract = result.abstract, isExpanded {
                    Text(abstract).font(.system(size: 11)).foregroundColor(.secondary)
                }

                HStack(spacing: 8) {
                    Button(isExpanded ? "Hide Abstract" : "Show Abstract") { onToggleAbstract() }
                        .buttonStyle(.plain).foregroundColor(.accentColor).font(.system(size: 11))
                    if let doi = result.doi {
                        Link("View DOI", destination: URL(string: "https://doi.org/\(doi)")!)
                            .font(.system(size: 11))
                    }
                }
            }

            Spacer()

            if inLibrary {
                Label("In Library", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 10)).foregroundColor(.green).padding(.top, 4)
            } else {
                Button { onAdd() } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 18)).foregroundColor(.accentColor)
                }
                .buttonStyle(.plain).padding(.top, 4).help("Add to Library")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(isSelected ? Color.accentColor.opacity(0.07) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture { onSelect() }
    }
}
