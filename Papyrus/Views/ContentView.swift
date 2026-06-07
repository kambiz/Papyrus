import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            if appState.isFullScreenReader, let paper = appState.readerPaper {
                FullScreenReaderView(paper: paper)
            } else {
                mainLayout
            }
        }
        .sheet(isPresented: $appState.showNewCollectionSheet)  { NewCollectionSheet().environmentObject(store) }
        .sheet(isPresented: $appState.showSmartCollectionSheet){ SmartCollectionSheet().environmentObject(store) }
        .sheet(isPresented: $appState.showCitationPicker)      { CitationPickerSheet().environmentObject(store).environmentObject(appState) }
        .sheet(isPresented: $appState.showImportSheet)         { ImportSheet().environmentObject(store) }
        .sheet(isPresented: $appState.showAbout)               { AboutSheet() }
        // Handle menu-bar notifications
        .onReceive(NotificationCenter.default.publisher(for: .showImport))      { _ in appState.showImportSheet = true }
        .onReceive(NotificationCenter.default.publisher(for: .showCitations))   { _ in appState.showCitationPicker = true }
        .onReceive(NotificationCenter.default.publisher(for: .toggleSidebar))   { _ in appState.showSidebar.toggle() }
        .onReceive(NotificationCenter.default.publisher(for: .toggleInspector)) { _ in appState.showInspector.toggle() }
        .onReceive(NotificationCenter.default.publisher(for: .setDisplayMode))  { n in
            if let mode = n.object as? LibraryDisplayMode { store.displayMode = mode }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleRead))  { _ in
            if let id = store.focusedPaper?.id { store.toggleRead(id) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleFlag))  { _ in
            if let id = store.focusedPaper?.id { store.toggleFlag(id) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openInReader)) { _ in
            if let paper = store.focusedPaper { appState.openInReader(paper) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .copyCitation)) { n in
            if let paper = store.focusedPaper, let style = n.object as? CitationStyle {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(store.citation(for: paper, style: style), forType: .string)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .moveToTrash)) { _ in
            if let id = store.focusedPaper?.id { store.deletePapers([id]) }
        }
    }

    // MARK: - Main Layout

    @ViewBuilder
    private var mainLayout: some View {
        NavigationSplitView(
            sidebar: {
                SidebarView()
                    .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 260)
            },
            content: {
                contentColumn
                    .navigationSplitViewColumnWidth(min: 260, ideal: 340, max: 500)
            },
            detail: {
                detailColumn
            }
        )
        .toolbar { toolbar }
    }

    @ViewBuilder
    private var contentColumn: some View {
        switch appState.navigationMode {
        case .library, .reader:
            LibraryListView()
        case .search:
            UnifiedSearchView()
        }
    }

    @ViewBuilder
    private var detailColumn: some View {
        if let paper = appState.readerPaper, appState.navigationMode == .reader {
            PDFReaderView(paper: paper)
        } else if let paper = store.focusedPaper {
            InspectorView(paper: paper)
        } else {
            EmptyDetailView()
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {

        // Leading: sidebar toggle
        ToolbarItem(placement: .navigation) {
            Button { appState.showSidebar.toggle() } label: {
                Image(systemName: "sidebar.leading")
            }
            .help("Toggle Sidebar")
        }

        // Center: library / search mode
        ToolbarItem(placement: .principal) {
            Picker("Mode", selection: $appState.navigationMode) {
                Image(systemName: "books.vertical").tag(AppState.NavigationMode.library)
                Image(systemName: "magnifyingglass").tag(AppState.NavigationMode.search)
            }
            .pickerStyle(.segmented)
            .frame(width: 80)
        }

        // Trailing group
        ToolbarItem(placement: .primaryAction) {
            HStack(spacing: 6) {
                // Sort menu
                Menu {
                    ForEach(LibrarySortField.allCases, id: \.self) { field in
                        Button {
                            if store.sortField == field {
                                store.sortAscending.toggle()
                            } else {
                                store.sortField = field
                                store.sortAscending = false
                            }
                        } label: {
                            HStack {
                                Text(field.rawValue)
                                if store.sortField == field {
                                    Image(systemName: store.sortAscending ? "chevron.up" : "chevron.down")
                                }
                            }
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
                .help("Sort By")

                // Display mode picker
                Picker("View", selection: $store.displayMode) {
                    Image(systemName: "list.bullet").tag(LibraryDisplayMode.list)
                    Image(systemName: "square.grid.2x2").tag(LibraryDisplayMode.grid)
                    Image(systemName: "tablecells").tag(LibraryDisplayMode.metadata)
                }
                .pickerStyle(.segmented)
                .frame(width: 90)

                // Inspector toggle
                Button { appState.showInspector.toggle() } label: {
                    Image(systemName: "sidebar.trailing")
                }
                .help("Toggle Inspector")

                // Search field
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary).font(.system(size: 12))
                    TextField("Search…", text: $store.searchQuery)
                        .textFieldStyle(.plain)
                        .frame(width: 150)
                    if !store.searchQuery.isEmpty {
                        Button { store.searchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))

                // Add paper
                Button { appState.showImportSheet = true } label: {
                    Image(systemName: "plus")
                }
                .help("Add Paper")
            }
        }
    }
}
