import SwiftUI
import PDFKit

// MARK: - PDF Reader View

struct PDFReaderView: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState
    let paper: Paper

    @State private var pdfView = PDFView()
    @State private var currentPage = 1
    @State private var totalPages  = 1
    @State private var zoom: CGFloat = 1.0
    @State private var showAnnotations = false

    // Annotation tools as a named struct to avoid tuple-in-ForEach error
    struct AnnotTool: Identifiable {
        let id: AppState.AnnotationTool
        let icon: String
        let label: String
    }
    private let tools: [AnnotTool] = [
        AnnotTool(id: .highlight,  icon: "highlighter",  label: "Highlight"),
        AnnotTool(id: .underline,  icon: "underline",    label: "Underline"),
        AnnotTool(id: .note,       icon: "note.text",    label: "Note"),
        AnnotTool(id: .freehand,   icon: "pencil",       label: "Freehand"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            readerToolbar
            Divider()
            HStack(spacing: 0) {
                PDFKitView(paper: paper, pdfView: $pdfView,
                           currentPage: $currentPage, totalPages: $totalPages)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if showAnnotations {
                    Divider()
                    AnnotationsPanel(paper: paper)
                        .frame(width: 220)
                }
            }
            Divider()
            statusBar
        }
        .background(Color(NSColor.underPageBackgroundColor))
    }

    // MARK: Toolbar

    private var readerToolbar: some View {
        HStack(spacing: 8) {
            Button {
                appState.navigationMode = .library
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "chevron.left")
                    Text("Library")
                }
                .font(.system(size: 12))
            }
            .buttonStyle(.borderless)
            .foregroundColor(.accentColor)

            Divider().frame(height: 18)

            Text(paper.title)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)

            Spacer()

            // Annotation tools
            HStack(spacing: 2) {
                ForEach(tools) { tool in
                    Button {
                        appState.activeAnnotationTool =
                            appState.activeAnnotationTool == tool.id ? .none : tool.id
                    } label: {
                        Image(systemName: tool.icon)
                            .padding(4)
                            .background(
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(appState.activeAnnotationTool == tool.id
                                          ? Color.accentColor.opacity(0.2) : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(tool.label)
                }

                if appState.activeAnnotationTool != .none {
                    Divider().frame(height: 18)
                    HStack(spacing: 3) {
                        ForEach(Annotation.AnnotationColor.allCases, id: \.self) { c in
                            Circle()
                                .fill(c.color)
                                .frame(width: 13, height: 13)
                                .overlay(Circle().stroke(Color.white, lineWidth:
                                    appState.activeAnnotationColor == c ? 2 : 0))
                                .onTapGesture { appState.activeAnnotationColor = c }
                        }
                    }
                }
            }

            Divider().frame(height: 18)

            // Zoom
            HStack(spacing: 4) {
                Button { adjustZoom(-0.25) } label: { Image(systemName: "minus.magnifyingglass") }
                    .buttonStyle(.borderless)
                Text(String(format: "%.0f%%", zoom * 100))
                    .font(.system(size: 11, design: .monospaced))
                    .frame(width: 38)
                    .onTapGesture { setZoom(1.0) }
                Button { adjustZoom(0.25) } label: { Image(systemName: "plus.magnifyingglass") }
                    .buttonStyle(.borderless)
            }

            Divider().frame(height: 18)

            Button { appState.isFullScreenReader = true } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
            }
            .buttonStyle(.borderless)

            Button { showAnnotations.toggle() } label: {
                Image(systemName: "sidebar.trailing")
                    .foregroundColor(showAnnotations ? .accentColor : .primary)
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: Status Bar

    private var statusBar: some View {
        HStack {
            Button { store.toggleRead(paper.id) } label: {
                Label(paper.isRead ? "Read" : "Unread",
                      systemImage: paper.isRead ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 11))
                    .foregroundColor(paper.isRead ? .green : .secondary)
            }
            .buttonStyle(.borderless)

            Divider().frame(height: 12)

            StarRating(rating: paper.rating, size: 11, interactive: true) { r in
                store.setRating(paper.id, rating: r)
            }

            Spacer()

            HStack(spacing: 6) {
                Button { goToPrevPage() } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.borderless)
                    .disabled(currentPage <= 1)
                Text("Page \(currentPage) of \(totalPages)")
                    .font(.system(size: 11)).foregroundColor(.secondary)
                Button { goToNextPage() } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(.borderless)
                    .disabled(currentPage >= totalPages)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: Helpers

    private func adjustZoom(_ delta: CGFloat) {
        zoom = max(0.25, min(4.0, zoom + delta))
        pdfView.scaleFactor = zoom
    }
    private func setZoom(_ z: CGFloat) {
        zoom = z
        pdfView.scaleFactor = zoom
    }
    private func goToPrevPage() {
        guard let doc = pdfView.document, currentPage > 1,
              let page = doc.page(at: currentPage - 2) else { return }
        pdfView.go(to: page)
        currentPage -= 1
    }
    private func goToNextPage() {
        guard let doc = pdfView.document, currentPage < totalPages,
              let page = doc.page(at: currentPage) else { return }
        pdfView.go(to: page)
        currentPage += 1
    }
}

// MARK: - PDFKit NSView Wrapper

struct PDFKitView: NSViewRepresentable {
    let paper: Paper
    @Binding var pdfView: PDFView
    @Binding var currentPage: Int
    @Binding var totalPages: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(currentPage: $currentPage, totalPages: $totalPages)
    }

    func makeNSView(context: Context) -> PDFView {
        let pv = PDFView()
        pv.displayMode      = .singlePageContinuous
        pv.autoScales       = true
        pv.displayDirection = .vertical
        pv.backgroundColor  = NSColor.underPageBackgroundColor
        pv.pageShadowsEnabled = true

        if let url = paper.pdfURL, let doc = PDFDocument(url: url) {
            pv.document = doc
            DispatchQueue.main.async {
                totalPages = doc.pageCount
            }
        }

        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.pageChanged(_:)),
            name: .PDFViewPageChanged,
            object: pv
        )

        DispatchQueue.main.async { pdfView = pv }
        return pv
    }

    func updateNSView(_ nsView: PDFView, context: Context) {}

    class Coordinator: NSObject {
        @Binding var currentPage: Int
        @Binding var totalPages: Int
        init(currentPage: Binding<Int>, totalPages: Binding<Int>) {
            _currentPage = currentPage
            _totalPages  = totalPages
        }
        @objc func pageChanged(_ note: Notification) {
            guard let pv = note.object as? PDFView,
                  let page = pv.currentPage,
                  let doc  = pv.document else { return }
            DispatchQueue.main.async {
                self.currentPage = doc.index(for: page) + 1
                self.totalPages  = doc.pageCount
            }
        }
    }
}

// MARK: - Annotations Panel

struct AnnotationsPanel: View {
    @EnvironmentObject var store: LibraryStore
    let paper: Paper
    private var live: Paper { store.allPapers.first { $0.id == paper.id } ?? paper }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Annotations")
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 10).padding(.vertical, 8)
            Divider()
            if live.annotations.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "pencil.slash")
                        .font(.system(size: 22))
                        .foregroundColor(Color(NSColor.quaternaryLabelColor))
                    Text("No annotations yet")
                        .font(.system(size: 12)).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(live.annotations) { ann in
                            AnnotationRow(annotation: ann)
                            Divider()
                        }
                    }
                }
            }
        }
        .background(Color(NSColor.windowBackgroundColor))
    }
}

struct AnnotationRow: View {
    let annotation: Annotation

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            RoundedRectangle(cornerRadius: 2)
                .fill(annotation.color.color)
                .frame(width: 3).padding(.vertical, 2)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Image(systemName: icon).font(.system(size: 10)).foregroundColor(annotation.color.color)
                    Text("Page \(annotation.page)").font(.system(size: 10)).foregroundColor(.secondary)
                }
                if let t = annotation.text  { Text(t).font(.system(size: 11)).lineLimit(3) }
                if let n = annotation.note  { Text(n).font(.system(size: 11)).italic().foregroundColor(.secondary).lineLimit(2) }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
    }

    private var icon: String {
        switch annotation.type {
        case .highlight: return "highlighter"
        case .underline: return "underline"
        case .note:      return "note.text"
        case .freehand:  return "pencil"
        }
    }
}

// MARK: - Full Screen Reader

struct FullScreenReaderView: View {
    @EnvironmentObject var appState: AppState
    let paper: Paper

    var body: some View {
        ZStack(alignment: .topTrailing) {
            PDFReaderView(paper: paper)
            Button { appState.isFullScreenReader = false } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .padding(12)
        }
    }
}
