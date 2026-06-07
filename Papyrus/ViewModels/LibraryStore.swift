import Foundation
import SwiftUI
import Combine

// MARK: - ImportItem (declared here so @Published var can reference it)

struct ImportItem: Identifiable {
    let id = UUID()
    let url: URL
    var state: ImportItemState
    var paper: Paper?

    enum ImportItemState {
        case pending, lookingUp, done(ImportResult), failed(String)

        var icon: String {
            switch self {
            case .pending:          return "clock"
            case .lookingUp:        return "arrow.triangle.2.circlepath"
            case .done(let r):      return r.isSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
            case .failed:           return "xmark.circle.fill"
            }
        }

        var color: Color {
            switch self {
            case .pending:          return .secondary
            case .lookingUp:        return .accentColor
            case .done(let r):      return r.isSuccess ? .green : .orange
            case .failed:           return .red
            }
        }

        var label: String {
            switch self {
            case .pending:          return "Waiting…"
            case .lookingUp:        return "Looking up metadata…"
            case .done(let r):      return r.description
            case .failed(let e):    return "Error: \(e)"
            }
        }
    }
}

// MARK: - LibraryStore

@MainActor
class LibraryStore: ObservableObject {

    // MARK: Published

    @Published var allPapers: [Paper] = []
    @Published var collections: [PaperCollection] = []
    @Published var trashedPapers: [Paper] = []
    @Published var selectedCollectionID: UUID?
    @Published var selectedPaperIDs: Set<UUID> = []
    @Published var focusedPaper: Paper?
    @Published var searchQuery: String = ""
    @Published var sortField: LibrarySortField = .dateAdded
    @Published var sortAscending: Bool = false
    @Published var displayMode: LibraryDisplayMode = .list
    @Published var isImporting: Bool = false
    @Published var importProgress: Double = 0
    @Published var importItems: [ImportItem] = []
    @Published var statusMessage: String = ""

    // MARK: Fixed collection IDs

    let libraryCollectionID = UUID()
    let recentlyAddedID     = UUID()
    let flaggedID           = UUID()
    let unreadID            = UUID()
    let trashID             = UUID()

    // MARK: Derived

    var selectedCollection: PaperCollection? {
        collections.first { $0.id == selectedCollectionID }
    }

    var visiblePapers: [Paper] {
        var result = papersForCollection(selectedCollectionID)
        if !searchQuery.isEmpty {
            let q = searchQuery.lowercased()
            result = result.filter {
                $0.title.lowercased().contains(q) ||
                $0.authorsString.lowercased().contains(q) ||
                ($0.journal?.lowercased().contains(q) ?? false) ||
                $0.keywords.contains { $0.lowercased().contains(q) } ||
                $0.tags.contains { $0.lowercased().contains(q) } ||
                ($0.abstract?.lowercased().contains(q) ?? false)
            }
        }
        return result.sorted(by: makeSortComparator())
    }

    var selectedPapers: [Paper] {
        allPapers.filter { selectedPaperIDs.contains($0.id) }
    }

    // MARK: Init

    init() {
        setupSystemCollections()
        loadSampleData()
    }

    private func setupSystemCollections() {
        collections = [
            PaperCollection(id: libraryCollectionID, name: "All Papers",       kind: .library,       icon: "books.vertical", sortOrder: 0,  smartFilter: nil, paperIDs: []),
            PaperCollection(id: recentlyAddedID,     name: "Recently Added",   kind: .recentlyAdded, icon: "clock",          sortOrder: 1,  smartFilter: nil, paperIDs: []),
            PaperCollection(id: flaggedID,           name: "Flagged",          kind: .flagged,       icon: "flag.fill",      sortOrder: 2,  smartFilter: nil, paperIDs: []),
            PaperCollection(id: unreadID,            name: "Unread",           kind: .unread,        icon: "circle.fill",    sortOrder: 3,  smartFilter: nil, paperIDs: []),
            PaperCollection(id: trashID,             name: "Trash",            kind: .trash,         icon: "trash",          sortOrder: 99, smartFilter: nil, paperIDs: []),
        ]
        selectedCollectionID = libraryCollectionID
    }

    // MARK: Paper Retrieval

    func papersForCollection(_ collectionID: UUID?) -> [Paper] {
        guard let id = collectionID else { return allPapers }
        if id == libraryCollectionID { return allPapers }
        if id == recentlyAddedID {
            let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
            return allPapers.filter { $0.dateAdded >= cutoff }
        }
        if id == flaggedID  { return allPapers.filter { $0.isFlagged } }
        if id == unreadID   { return allPapers.filter { !$0.isRead } }
        if id == trashID    { return trashedPapers }
        if let col = collections.first(where: { $0.id == id }) {
            switch col.kind {
            case .manual:
                return allPapers.filter { col.paperIDs.contains($0.id) }
            case .smart:
                guard let filter = col.smartFilter else { return [] }
                return allPapers.filter { matchesSmartFilter($0, filter: filter) }
            default:
                return allPapers
            }
        }
        return allPapers
    }

    private func matchesSmartFilter(_ paper: Paper, filter: SmartFilter) -> Bool {
        let results = filter.rules.map { rule -> Bool in
            switch rule.field {
            case .title:     return paper.title.lowercased().contains(rule.value.lowercased())
            case .author:    return paper.authorsString.lowercased().contains(rule.value.lowercased())
            case .journal:   return (paper.journal ?? "").lowercased().contains(rule.value.lowercased())
            case .year:      return paper.year.map { String($0) } == rule.value
            case .keyword:   return paper.keywords.contains { $0.lowercased().contains(rule.value.lowercased()) }
            case .tag:       return paper.tags.contains { $0.lowercased().contains(rule.value.lowercased()) }
            case .rating:    return paper.rating >= (Int(rule.value) ?? 0)
            case .isRead:    return paper.isRead
            case .isFlagged: return paper.isFlagged
            }
        }
        return filter.matchAll ? results.allSatisfy { $0 } : results.contains { $0 }
    }

    private func makeSortComparator() -> (Paper, Paper) -> Bool {
        let field = sortField
        let asc   = sortAscending
        return { a, b in
            let less: Bool
            switch field {
            case .title:        less = a.title < b.title
            case .author:       less = a.authorsString < b.authorsString
            case .year:         less = (a.year ?? 0) < (b.year ?? 0)
            case .journal:      less = (a.journal ?? "") < (b.journal ?? "")
            case .dateAdded:    less = a.dateAdded < b.dateAdded
            case .dateModified: less = a.dateModified < b.dateModified
            case .rating:       less = a.rating < b.rating
            }
            return asc ? less : !less
        }
    }

    // MARK: Stats

    var unreadCount:  Int { allPapers.filter { !$0.isRead }.count }
    var flaggedCount: Int { allPapers.filter { $0.isFlagged }.count }
    var recentCount:  Int {
        let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        return allPapers.filter { $0.dateAdded >= cutoff }.count
    }

    func count(for collectionID: UUID) -> Int {
        if collectionID == libraryCollectionID { return allPapers.count }
        if collectionID == recentlyAddedID     { return recentCount }
        if collectionID == flaggedID           { return flaggedCount }
        if collectionID == unreadID            { return unreadCount }
        if collectionID == trashID             { return trashedPapers.count }
        return papersForCollection(collectionID).count
    }

    // MARK: CRUD

    func addPaper(_ paper: Paper) {
        var p = paper
        p.dateAdded    = Date()
        p.dateModified = Date()
        allPapers.insert(p, at: 0)
        statusMessage = "Added \u{201C}\(paper.title)\u{201D}"
    }

    func updatePaper(_ paper: Paper) {
        if let idx = allPapers.firstIndex(where: { $0.id == paper.id }) {
            var p = paper
            p.dateModified = Date()
            allPapers[idx] = p
        }
    }

    func deletePapers(_ ids: Set<UUID>) {
        let toTrash = allPapers.filter { ids.contains($0.id) }
        trashedPapers.append(contentsOf: toTrash)
        allPapers.removeAll { ids.contains($0.id) }
        selectedPaperIDs.subtract(ids)
        if let focused = focusedPaper, ids.contains(focused.id) { focusedPaper = nil }
        statusMessage = "Moved \(toTrash.count) paper(s) to Trash"
    }

    func toggleRead(_ id: UUID) {
        guard let idx = allPapers.firstIndex(where: { $0.id == id }) else { return }
        allPapers[idx].isRead.toggle()
        allPapers[idx].dateModified = Date()
        if focusedPaper?.id == id { focusedPaper = allPapers[idx] }
    }

    func toggleFlag(_ id: UUID) {
        guard let idx = allPapers.firstIndex(where: { $0.id == id }) else { return }
        allPapers[idx].isFlagged.toggle()
        allPapers[idx].dateModified = Date()
        if focusedPaper?.id == id { focusedPaper = allPapers[idx] }
    }

    func setRating(_ id: UUID, rating: Int) {
        guard let idx = allPapers.firstIndex(where: { $0.id == id }) else { return }
        allPapers[idx].rating = rating
        allPapers[idx].dateModified = Date()
        if focusedPaper?.id == id { focusedPaper = allPapers[idx] }
    }

    func setColorLabel(_ id: UUID, color: PaperColor) {
        guard let idx = allPapers.firstIndex(where: { $0.id == id }) else { return }
        allPapers[idx].colorLabel = color
        allPapers[idx].dateModified = Date()
        if focusedPaper?.id == id { focusedPaper = allPapers[idx] }
    }

    // MARK: Collections CRUD

    func addCollection(name: String, kind: PaperCollection.CollectionKind = .manual, smartFilter: SmartFilter? = nil) {
        let icon: String = kind == .smart ? "gearshape" : "folder"
        let col = PaperCollection(id: UUID(), name: name, kind: kind, icon: icon,
                                  sortOrder: collections.count, smartFilter: smartFilter, paperIDs: [])
        collections.append(col)
    }

    func renameCollection(_ id: UUID, to name: String) {
        guard let idx = collections.firstIndex(where: { $0.id == id }) else { return }
        collections[idx].name = name
    }

    func deleteCollection(_ id: UUID) {
        collections.removeAll { $0.id == id }
        if selectedCollectionID == id { selectedCollectionID = libraryCollectionID }
    }

    func addPapers(_ paperIDs: [UUID], toCollection collectionID: UUID) {
        guard let idx = collections.firstIndex(where: { $0.id == collectionID }) else { return }
        for pid in paperIDs where !collections[idx].paperIDs.contains(pid) {
            collections[idx].paperIDs.append(pid)
        }
    }

    // MARK: Citation

    func citation(for paper: Paper, style: CitationStyle) -> String {
        let authors = paper.authors.map { "\($0.lastName), \(String($0.firstName.prefix(1)))." }.joined(separator: ", ")
        let year    = paper.year.map { "(\($0))." } ?? "(n.d.)."
        let journal = paper.journal ?? ""
        switch style {
        case .apa:
            return "\(authors) \(year) \(paper.title). \(journal)."
        case .bibtex:
            let allAuthors = paper.authors.map { $0.displayName }.joined(separator: " and ")
            return "@article{\(paper.citeKey),\n  title   = {\(paper.title)},\n  author  = {\(allAuthors)},\n  journal = {\(journal)},\n  year    = {\(paper.year.map { String($0) } ?? "")},\n  doi     = {\(paper.doi ?? "")}\n}"
        case .mla:
            return "\(authors). \"\(paper.title).\" \(journal) \(year)"
        default:
            return "\(paper.shortCitation). \(journal)."
        }
    }

    // MARK: PDF Import with Metadata Lookup

    func importPDFs(from urls: [URL]) {
        importItems    = urls.map { ImportItem(url: $0, state: .pending) }
        isImporting    = true
        importProgress = 0

        Task {
            for i in importItems.indices {
                let url = importItems[i].url
                importItems[i].state = .lookingUp
                let (paper, result) = await MetadataLookupService.shared.importPDF(from: url)
                importItems[i].paper = paper
                importItems[i].state = .done(result)
                addPaper(paper)
                importProgress = Double(i + 1) / Double(importItems.count)
            }
            isImporting = false
            let succeeded = importItems.filter {
                if case .done(let r) = $0.state { return r.isSuccess }
                return false
            }.count
            statusMessage = "Imported \(urls.count) PDF\(urls.count == 1 ? "" : "s") \u{2014} \(succeeded) auto-matched"
        }
    }

    // MARK: Sample Data

    private func loadSampleData() {
        allPapers = [
            make("Attention Is All You Need",
                 [("Ashish","Vaswani"),("Noam","Shazeer"),("Niki","Parmar")],
                 "Advances in Neural Information Processing Systems", 2017,
                 doi: "10.48550/arXiv.1706.03762",
                 abstract: "We propose a new simple network architecture, the Transformer, based solely on attention mechanisms.",
                 keywords: ["transformers","attention","NLP","deep learning"],
                 rating: 5, isRead: true, isFlagged: true),
            make("Deep Residual Learning for Image Recognition",
                 [("Kaiming","He"),("Xiangyu","Zhang")],
                 "CVPR", 2016,
                 doi: "10.1109/CVPR.2016.90",
                 abstract: "We present a residual learning framework to ease training of very deep networks.",
                 keywords: ["ResNet","image recognition","skip connections"],
                 rating: 5, isRead: true),
            make("BERT: Pre-training of Deep Bidirectional Transformers",
                 [("Jacob","Devlin"),("Ming-Wei","Chang")],
                 "NAACL", 2019,
                 doi: "10.18653/v1/N19-1423",
                 abstract: "We introduce BERT, a new language representation model.",
                 keywords: ["BERT","language model","NLP","pre-training"],
                 rating: 4, isRead: false, isFlagged: true),
            make("Playing Atari with Deep Reinforcement Learning",
                 [("Volodymyr","Mnih"),("Koray","Kavukcuoglu")],
                 "arXiv", 2013,
                 abstract: "We present the first deep learning model to learn control policies from high-dimensional sensory input.",
                 keywords: ["reinforcement learning","Atari","DQN"],
                 rating: 4, isRead: true),
            make("Generative Adversarial Networks",
                 [("Ian","Goodfellow"),("Jean","Pouget-Abadie")],
                 "Advances in Neural Information Processing Systems", 2014,
                 abstract: "We propose a new framework for estimating generative models via an adversarial process.",
                 keywords: ["GANs","generative models","deep learning"],
                 rating: 5, isRead: true, colorLabel: .blue),
            make("Dropout: A Simple Way to Prevent Neural Networks from Overfitting",
                 [("Nitish","Srivastava"),("Geoffrey","Hinton")],
                 "Journal of Machine Learning Research", 2014,
                 abstract: "We present Dropout, a technique for addressing overfitting in large neural networks.",
                 keywords: ["dropout","regularization","overfitting"],
                 rating: 4, isRead: true, colorLabel: .green),
            make("Adam: A Method for Stochastic Optimization",
                 [("Diederik P.","Kingma"),("Jimmy","Ba")],
                 "ICLR", 2015,
                 abstract: "We introduce Adam, an algorithm for first-order gradient-based optimization.",
                 keywords: ["Adam","optimization","gradient descent"],
                 rating: 5, isRead: true),
            make("Language Models are Few-Shot Learners",
                 [("Tom","Brown"),("Benjamin","Mann")],
                 "Advances in Neural Information Processing Systems", 2020,
                 doi: "10.48550/arXiv.2005.14165",
                 abstract: "We demonstrate that scaling language models greatly improves few-shot performance.",
                 keywords: ["GPT-3","language model","few-shot"],
                 rating: 5, isRead: false, isFlagged: true, colorLabel: .orange),
            make("An Image is Worth 16x16 Words",
                 [("Alexey","Dosovitskiy"),("Lucas","Beyer")],
                 "ICLR", 2021,
                 doi: "10.48550/arXiv.2010.11929",
                 abstract: "A pure transformer applied to image patches performs very well on image classification.",
                 keywords: ["ViT","vision transformer","image recognition"],
                 rating: 4, isRead: false),
            make("ImageNet Large Scale Visual Recognition Challenge",
                 [("Olga","Russakovsky"),("Jia","Deng")],
                 "International Journal of Computer Vision", 2015,
                 abstract: "The ImageNet LSVRC benchmark for object classification and detection.",
                 keywords: ["ImageNet","computer vision","benchmark"],
                 rating: 3, isRead: false),
        ]

        let mlCol = PaperCollection(id: UUID(), name: "Machine Learning Basics", kind: .manual, icon: "folder",
                                    sortOrder: 10, smartFilter: nil,
                                    paperIDs: Array(allPapers.prefix(5).map { $0.id }))
        let nlpCol = PaperCollection(id: UUID(), name: "NLP Papers", kind: .manual, icon: "folder",
                                     sortOrder: 11, smartFilter: nil,
                                     paperIDs: [allPapers[0].id, allPapers[2].id, allPapers[7].id])
        let toRead = PaperCollection(id: UUID(), name: "To Read", kind: .smart, icon: "gearshape",
                                     sortOrder: 12,
                                     smartFilter: SmartFilter(rules: [
                                         SmartFilter.FilterRule(field: .isRead, op: .isFalse, value: "false")
                                     ], matchAll: true),
                                     paperIDs: [])
        collections.append(contentsOf: [mlCol, nlpCol, toRead])
    }

    private func make(
        _ title: String,
        _ authorPairs: [(String,String)],
        _ journal: String,
        _ year: Int,
        doi: String? = nil,
        abstract: String? = nil,
        keywords: [String] = [],
        rating: Int = 0,
        isRead: Bool = false,
        isFlagged: Bool = false,
        colorLabel: PaperColor = .none
    ) -> Paper {
        let authors = authorPairs.map { Author(firstName: $0.0, lastName: $0.1) }
        var p = Paper(title: title, authors: authors, journal: journal, year: year)
        p.doi = doi
        p.abstract = abstract
        p.keywords = keywords
        p.rating = rating
        p.isRead = isRead
        p.isFlagged = isFlagged
        p.colorLabel = colorLabel
        p.dateAdded = Date().addingTimeInterval(-Double.random(in: 0...(86400 * 60)))
        p.notes = isRead ? "Interesting approach. Should revisit section 3." : ""
        return p
    }
}
