import Foundation
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Paper

struct Paper: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var authors: [Author]
    var journal: String?
    var volume: String?
    var issue: String?
    var pages: String?
    var year: Int?
    var doi: String?
    var abstract: String?
    var keywords: [String]
    var tags: [String]
    var citeKey: String
    var rating: Int
    var colorLabel: PaperColor
    var isRead: Bool
    var isFlagged: Bool
    var dateAdded: Date
    var dateModified: Date
    var pdfURL: URL?
    var notes: String
    var annotations: [Annotation]
    var collectionIDs: [UUID]

    init(title: String, authors: [Author] = [], journal: String? = nil, year: Int? = nil) {
        self.title = title
        self.authors = authors
        self.journal = journal
        self.year = year
        self.keywords = []
        self.tags = []
        self.citeKey = ""
        self.rating = 0
        self.colorLabel = .none
        self.isRead = false
        self.isFlagged = false
        self.dateAdded = Date()
        self.dateModified = Date()
        self.notes = ""
        self.annotations = []
        self.collectionIDs = []
        self.citeKey = Paper.generateCiteKey(authors: authors, year: year)
    }

    static func generateCiteKey(authors: [Author], year: Int?) -> String {
        let lastName = authors.first?.lastName ?? "Unknown"
        let yr = year.map { String($0) } ?? "nd"
        return "\(lastName)\(yr)"
    }

    var authorsString: String {
        if authors.isEmpty { return "Unknown Author" }
        if authors.count == 1 { return authors[0].displayName }
        if authors.count == 2 { return "\(authors[0].lastName) & \(authors[1].lastName)" }
        return "\(authors[0].lastName) et al."
    }

    var shortCitation: String {
        "\(authorsString) (\(year.map { String($0) } ?? "n.d."))"
    }

    var hasPDF: Bool { pdfURL != nil }
}

// MARK: - Author

struct Author: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var firstName: String
    var lastName: String
    var middleName: String?

    var displayName: String {
        firstName.isEmpty ? lastName : "\(firstName) \(lastName)"
    }

    var formalName: String {
        guard !firstName.isEmpty else { return lastName }
        return "\(lastName), \(firstName.prefix(1))."
    }
}

// MARK: - PaperCollection

struct PaperCollection: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var kind: CollectionKind
    var icon: String
    var sortOrder: Int
    var smartFilter: SmartFilter?
    var paperIDs: [UUID]

    enum CollectionKind: String, Codable, CaseIterable {
        case library, manual, smart, recentlyAdded, recentlyRead, flagged, unread, needsCitekey, trash
    }
}

// MARK: - SmartFilter

struct SmartFilter: Codable, Hashable {
    var rules: [FilterRule]
    var matchAll: Bool

    struct FilterRule: Codable, Hashable, Identifiable {
        var id: UUID = UUID()
        var field: FilterField
        var op: FilterOperator
        var value: String

        enum FilterField: String, Codable, CaseIterable {
            case title, author, journal, year, keyword, tag, rating, isRead, isFlagged
        }

        enum FilterOperator: String, Codable, CaseIterable {
            case contains, equals, notContains, greaterThan, lessThan, isTrue, isFalse
        }
    }
}

// MARK: - Annotation

struct Annotation: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var type: AnnotationType
    var color: AnnotationColor
    var page: Int
    var rectX: CGFloat
    var rectY: CGFloat
    var rectW: CGFloat
    var rectH: CGFloat
    var text: String?
    var note: String?
    var dateCreated: Date

    enum AnnotationType: String, Codable {
        case highlight, underline, note, freehand
    }

    enum AnnotationColor: String, Codable, CaseIterable {
        case yellow, green, blue, pink, purple, orange

        var color: Color {
            switch self {
            case .yellow:  return .yellow
            case .green:   return .green
            case .blue:    return .blue
            case .pink:    return Color(red: 1, green: 0.4, blue: 0.6)
            case .purple:  return .purple
            case .orange:  return .orange
            }
        }
    }
}

// MARK: - PaperColor

enum PaperColor: String, Codable, CaseIterable {
    case none, red, orange, yellow, green, blue, purple, gray

    var color: Color? {
        switch self {
        case .none:   return nil
        case .red:    return .red
        case .orange: return .orange
        case .yellow: return .yellow
        case .green:  return .green
        case .blue:   return .blue
        case .purple: return .purple
        case .gray:   return .gray
        }
    }

    var label: String { rawValue.capitalized }
}

// MARK: - SearchResult

struct SearchResult: Identifiable, Hashable {
    var id: String
    var title: String
    var authors: [Author]
    var journal: String?
    var year: Int?
    var doi: String?
    var abstract: String?
    var source: SearchSource
    var hasPDF: Bool

    enum SearchSource: String, CaseIterable {
        case pubMed        = "PubMed"
        case arXiv         = "arXiv"
        case crossRef      = "CrossRef"
        case googleScholar = "Google Scholar"
        case webOfScience  = "Web of Science"
        case scopus        = "Scopus"
        case ieee          = "IEEE Xplore"
        case acm           = "ACM Digital Library"

        var icon: String {
            switch self {
            case .pubMed:        return "cross.case"
            case .arXiv:         return "function"
            case .crossRef:      return "link"
            case .googleScholar: return "magnifyingglass"
            case .webOfScience:  return "globe"
            case .scopus:        return "doc.text.magnifyingglass"
            case .ieee:          return "bolt"
            case .acm:           return "desktopcomputer"
            }
        }
    }
}

// MARK: - Enums

enum LibrarySortField: String, CaseIterable {
    case title       = "Title"
    case author      = "Author"
    case year        = "Year"
    case journal     = "Journal"
    case dateAdded   = "Date Added"
    case dateModified = "Date Modified"
    case rating      = "Rating"
}

enum LibraryDisplayMode: String, CaseIterable {
    case list     = "List"
    case grid     = "Grid"
    case metadata = "Metadata"
}

enum CitationStyle: String, CaseIterable {
    case apa       = "APA"
    case mla       = "MLA"
    case chicago   = "Chicago"
    case vancouver = "Vancouver"
    case harvard   = "Harvard"
    case ieee      = "IEEE"
    case nature    = "Nature"
    case science   = "Science"
    case acs       = "ACS"
    case bibtex    = "BibTeX"
}

// MARK: - ImportResult (defined here so LibraryStore can reference it)

enum ImportResult {
    case successDOI(String)
    case successPMID(String)
    case successTitleSearch(String)
    case noMetadataFound
    case failedExtraction

    var description: String {
        switch self {
        case .successDOI(let doi):        return "Matched via DOI: \(doi)"
        case .successPMID(let pmid):      return "Matched via PubMed ID: \(pmid)"
        case .successTitleSearch:         return "Matched via title search"
        case .noMetadataFound:            return "No metadata found — added as stub"
        case .failedExtraction:           return "Could not read PDF text"
        }
    }

    var icon: String {
        switch self {
        case .successDOI, .successPMID, .successTitleSearch: return "checkmark.circle.fill"
        case .noMetadataFound, .failedExtraction:            return "exclamationmark.triangle.fill"
        }
    }

    var isSuccess: Bool {
        switch self {
        case .successDOI, .successPMID, .successTitleSearch: return true
        default: return false
        }
    }
}
