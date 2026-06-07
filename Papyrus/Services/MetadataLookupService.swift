import Foundation
import PDFKit

// MARK: - MetadataLookupService

actor MetadataLookupService {

    static let shared = MetadataLookupService()

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.httpAdditionalHeaders = ["User-Agent": "Papers-Modern/3.0 (mailto:papers@example.com)"]
        return URLSession(configuration: cfg)
    }()

    // MARK: Public Entry Point

    func importPDF(from url: URL) async -> (Paper, ImportResult) {
        var stub = Paper(title: url.deletingPathExtension().lastPathComponent)
        stub.pdfURL = url

        guard let pdfText = Self.extractPDFText(from: url) else {
            return (stub, .failedExtraction)
        }

        // 1. DOI → CrossRef
        if let doi = Self.extractDOI(from: pdfText),
           let paper = try? await lookupCrossRef(doi: doi) {
            return (withPDF(paper, url), .successDOI(doi))
        }

        // 2. PMID → PubMed
        if let pmid = Self.extractPMID(from: pdfText),
           let paper = try? await lookupPubMed(pmid: pmid) {
            return (withPDF(paper, url), .successPMID(pmid))
        }

        // 3. Title search → CrossRef then PubMed
        if let candidate = Self.extractCandidateTitle(from: pdfText) {
            if let paper = try? await searchCrossRef(title: candidate) {
                return (withPDF(paper, url), .successTitleSearch(candidate))
            }
            if let paper = try? await searchPubMed(title: candidate) {
                return (withPDF(paper, url), .successTitleSearch(candidate))
            }
        }

        // Fallback: use best-guess title from text
        if let candidate = Self.extractCandidateTitle(from: pdfText) {
            stub.title = candidate
        }
        return (stub, .noMetadataFound)
    }

    private func withPDF(_ paper: Paper, _ url: URL) -> Paper {
        var p = paper; p.pdfURL = url; return p
    }

    // MARK: PDF Text Extraction (nonisolated — no actor state accessed)

    static func extractPDFText(from url: URL) -> String? {
        guard let doc = PDFDocument(url: url) else { return nil }
        let pages = min(doc.pageCount, 3)
        var text = ""
        for i in 0..<pages {
            text += (doc.page(at: i)?.string ?? "") + "\n"
        }
        return text.isEmpty ? nil : text
    }

    // MARK: DOI Extraction

    static func extractDOI(from text: String) -> String? {
        let patterns = [
            #"(?:doi:|DOI:|https?://(?:dx\.)?doi\.org/)(10\.\d{4,9}/[^\s"'<>]+)"#,
            #"\b(10\.\d{4,9}/[^\s"'<>,;\]\)]+)"#,
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  let range = Range(match.range(at: 1), in: text) else { continue }
            var doi = String(text[range]).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:)]}\"'"))
            if doi.hasPrefix("10.") { return doi }
        }
        return nil
    }

    // MARK: PMID Extraction

    static func extractPMID(from text: String) -> String? {
        let patterns = [
            #"PMID[:\s]+(\d{6,9})"#,
            #"pubmed\.ncbi\.nlm\.nih\.gov/(\d{6,9})"#,
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  let range = Range(match.range(at: 1), in: text) else { continue }
            return String(text[range])
        }
        return nil
    }

    // MARK: Candidate Title

    static func extractCandidateTitle(from text: String) -> String? {
        let line = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.count > 15 && $0.count < 300 }
            .filter { line in
                let l = line.lowercased()
                return !l.hasPrefix("journal") && !l.hasPrefix("volume") &&
                       !l.hasPrefix("©") && !l.hasPrefix("copyright") &&
                       !l.hasPrefix("received") && !l.hasPrefix("doi") &&
                       !line.contains("@") &&
                       line.filter({ $0.isNumber }).count < line.count / 2
            }
            .first
        return line.map { String($0.prefix(120)) }
    }

    // MARK: CrossRef DOI Lookup

    func lookupCrossRef(doi: String) async throws -> Paper? {
        let encoded = doi.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? doi
        guard let url = URL(string: "https://api.crossref.org/works/\(encoded)") else { return nil }
        let (data, resp) = try await session.data(from: url)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try JSONDecoder().decode(CrossRefWorkResponse.self, from: data).message.toPaper()
    }

    // MARK: CrossRef Title Search

    func searchCrossRef(title: String) async throws -> Paper? {
        var comps = URLComponents(string: "https://api.crossref.org/works")!
        comps.queryItems = [
            URLQueryItem(name: "query.title", value: title),
            URLQueryItem(name: "rows", value: "1"),
            URLQueryItem(name: "select", value: "DOI,title,author,published,container-title,volume,issue,page,abstract,subject"),
        ]
        guard let url = comps.url else { return nil }
        let (data, resp) = try await session.data(from: url)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let response = try JSONDecoder().decode(CrossRefSearchResponse.self, from: data)
        guard let first = response.message.items.first else { return nil }
        let resultTitle = first.title?.first ?? ""
        guard titleSimilarity(title, resultTitle) > 0.4 else { return nil }
        return first.toPaper()
    }

    // MARK: PubMed PMID Lookup

    func lookupPubMed(pmid: String) async throws -> Paper? {
        var comps = URLComponents(string: "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esummary.fcgi")!
        comps.queryItems = [
            URLQueryItem(name: "db", value: "pubmed"),
            URLQueryItem(name: "id", value: pmid),
            URLQueryItem(name: "retmode", value: "json"),
        ]
        guard let url = comps.url else { return nil }
        let (data, _) = try await session.data(from: url)
        let response = try JSONDecoder().decode(PubMedSummaryResponse.self, from: data)
        return response.result[pmid]?.toPaper()
    }

    // MARK: PubMed Title Search

    func searchPubMed(title: String) async throws -> Paper? {
        var comps = URLComponents(string: "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi")!
        comps.queryItems = [
            URLQueryItem(name: "db", value: "pubmed"),
            URLQueryItem(name: "term", value: title + "[Title]"),
            URLQueryItem(name: "retmax", value: "1"),
            URLQueryItem(name: "retmode", value: "json"),
        ]
        guard let url = comps.url else { return nil }
        let (data, _) = try await session.data(from: url)
        let search = try JSONDecoder().decode(PubMedSearchResponse.self, from: data)
        guard let pmid = search.esearchresult.idlist.first else { return nil }
        return try await lookupPubMed(pmid: pmid)
    }

    // MARK: Helpers

    private func titleSimilarity(_ a: String, _ b: String) -> Double {
        let wa = Set(a.lowercased().components(separatedBy: .whitespaces).filter { $0.count > 3 })
        let wb = Set(b.lowercased().components(separatedBy: .whitespaces).filter { $0.count > 3 })
        guard !wa.isEmpty else { return 0 }
        return Double(wa.intersection(wb).count) / Double(wa.count)
    }
}

// MARK: - CrossRef Models

struct CrossRefWorkResponse: Codable {
    let message: CrossRefWork
}

struct CrossRefSearchResponse: Codable {
    let message: CrossRefSearchMessage
}

struct CrossRefSearchMessage: Codable {
    let items: [CrossRefWork]
}

struct CrossRefWork: Codable {
    let DOI: String?
    let title: [String]?
    let author: [CrossRefAuthor]?
    let published: CrossRefDate?
    let containerTitle: [String]?
    let volume: String?
    let issue: String?
    let page: String?
    let abstract: String?
    let subject: [String]?

    enum CodingKeys: String, CodingKey {
        case DOI, title, author, published, volume, issue, page, abstract, subject
        case containerTitle = "container-title"
    }

    func toPaper() -> Paper {
        let authorList = (author ?? []).map { a in
            Author(firstName: a.given ?? "", lastName: a.family ?? a.name ?? "")
        }
        let year: Int? = published?.dateParts?.first?.first ?? nil
        var p = Paper(
            title: title?.first?.htmlStripped ?? "Unknown Title",
            authors: authorList,
            journal: containerTitle?.first,
            year: year
        )
        p.doi      = DOI
        p.volume   = volume
        p.issue    = issue
        p.pages    = page
        p.abstract = abstract?.htmlStripped
        p.keywords = subject ?? []
        p.citeKey  = Paper.generateCiteKey(authors: authorList, year: year)
        return p
    }
}

struct CrossRefAuthor: Codable {
    let given: String?
    let family: String?
    let name: String?
}

struct CrossRefDate: Codable {
    // CrossRef returns [[Int]] but sometimes has nulls; decode as [[Int?]] to be safe
    let dateParts: [[Int?]]?
    enum CodingKeys: String, CodingKey { case dateParts = "date-parts" }
}

// MARK: - PubMed Models

struct PubMedSearchResponse: Codable {
    let esearchresult: PubMedSearchResult
}

struct PubMedSearchResult: Codable {
    let idlist: [String]
}

struct PubMedSummaryResponse: Codable {
    let result: [String: PubMedArticle]
}

struct PubMedArticle: Codable {
    let title: String?
    let authors: [PubMedAuthor]?
    let source: String?
    let pubdate: String?
    let volume: String?
    let issue: String?
    let pages: String?
    let elocationid: String?

    func toPaper() -> Paper {
        let authorList = (authors ?? []).map { a -> Author in
            let parts = (a.name ?? "").components(separatedBy: " ")
            return Author(firstName: parts.dropFirst().joined(separator: " "), lastName: parts.first ?? "")
        }
        let year = pubdate.flatMap { Int($0.components(separatedBy: " ").first ?? "") }
        // Extract DOI from elocationid field (e.g. "doi: 10.1234/...")
        let doi = elocationid.flatMap { MetadataLookupService.extractDOI(from: $0) }
        var p = Paper(title: title?.htmlStripped ?? "Unknown Title", authors: authorList,
                      journal: source, year: year)
        p.doi     = doi
        p.volume  = volume
        p.issue   = issue
        p.pages   = pages
        p.citeKey = Paper.generateCiteKey(authors: authorList, year: year)
        return p
    }
}

struct PubMedAuthor: Codable {
    let name: String?
    let authtype: String?
}

// MARK: - String HTML helper

extension String {
    var htmlStripped: String {
        self
            .replacingOccurrences(of: "&amp;",  with: "&")
            .replacingOccurrences(of: "&lt;",   with: "<")
            .replacingOccurrences(of: "&gt;",   with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;",  with: "'")
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
