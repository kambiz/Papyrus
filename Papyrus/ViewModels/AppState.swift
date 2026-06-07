import SwiftUI
import Combine

@MainActor
class AppState: ObservableObject {

    // MARK: Navigation

    enum NavigationMode: String, Hashable {
        case library, search, reader
    }

    @Published var navigationMode: NavigationMode = .library
    @Published var showInspector: Bool = true
    @Published var showSidebar: Bool   = true

    // MARK: Reader

    @Published var readerPaper: Paper?
    @Published var isFullScreenReader: Bool = false
    @Published var activeAnnotationTool: AnnotationTool = .none
    @Published var activeAnnotationColor: Annotation.AnnotationColor = .yellow

    enum AnnotationTool: Equatable {
        case none, highlight, underline, note, freehand
    }

    // MARK: Inspector

    enum InspectorTab: String, CaseIterable {
        case overview  = "Overview"
        case keywords  = "Keywords"
        case notes     = "Notes"
        case related   = "Related"
        case citations = "Citations"
    }

    @Published var inspectorTab: InspectorTab = .overview

    // MARK: Sheets

    @Published var showImportSheet:          Bool = false
    @Published var showExportSheet:          Bool = false
    @Published var showNewCollectionSheet:   Bool = false
    @Published var showSmartCollectionSheet: Bool = false
    @Published var showPreferences:          Bool = false
    @Published var showAbout:                Bool = false
    @Published var showCitationPicker:       Bool = false

    // MARK: Actions

    func openInReader(_ paper: Paper) {
        readerPaper    = paper
        navigationMode = .reader
    }

    func closeReader() {
        navigationMode = .library
        readerPaper    = nil
    }
}
