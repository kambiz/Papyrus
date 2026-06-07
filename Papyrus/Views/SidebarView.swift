import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState
    @State private var editingID: UUID?
    @State private var editingName = ""
    @State private var deleteTarget: PaperCollection?

    private var systemCollections: [PaperCollection] {
        store.collections
            .filter { [.library, .recentlyAdded, .flagged, .unread, .trash].contains($0.kind) }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private var userCollections: [PaperCollection] {
        store.collections
            .filter { $0.kind == .manual }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private var smartCollections: [PaperCollection] {
        store.collections
            .filter { $0.kind == .smart }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        List(selection: $store.selectedCollectionID) {

            Section("Library") {
                ForEach(systemCollections) { col in
                    SidebarRow(collection: col, count: store.count(for: col.id))
                        .tag(col.id)
                }
            }

            if !userCollections.isEmpty || !smartCollections.isEmpty {
                Section("Collections") {
                    ForEach(userCollections + smartCollections) { col in
                        collectionRow(col).tag(col.id)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) { footer }
        .alert("Delete Collection", isPresented: .init(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } }
        )) {
            Button("Delete", role: .destructive) {
                if let col = deleteTarget { store.deleteCollection(col.id) }
                deleteTarget = nil
            }
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: {
            Text("Delete \"\(deleteTarget?.name ?? "")\"? Papers will not be deleted.")
        }
    }

    @ViewBuilder
    private func collectionRow(_ col: PaperCollection) -> some View {
        if editingID == col.id {
            HStack(spacing: 6) {
                Image(systemName: col.icon).foregroundColor(.accentColor).frame(width: 16)
                TextField("Name", text: $editingName, onCommit: {
                    if !editingName.trimmingCharacters(in: .whitespaces).isEmpty {
                        store.renameCollection(col.id, to: editingName)
                    }
                    editingID = nil
                })
                .textFieldStyle(.plain)
            }
        } else {
            SidebarRow(collection: col, count: store.count(for: col.id))
                .contextMenu {
                    Button("Rename") {
                        editingID   = col.id
                        editingName = col.name
                    }
                    Divider()
                    Button("Delete Collection", role: .destructive) {
                        deleteTarget = col
                    }
                }
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            Button { appState.showNewCollectionSheet = true } label: {
                Image(systemName: "folder.badge.plus")
            }
            .buttonStyle(.borderless)
            .help("New Collection")

            Button { appState.showSmartCollectionSheet = true } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 11))
            }
            .buttonStyle(.borderless)
            .help("New Smart Collection")

            Spacer()

            Text("\(store.allPapers.count) papers")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(NSColor.windowBackgroundColor))
    }
}

// MARK: - Sidebar Row

struct SidebarRow: View {
    let collection: PaperCollection
    let count: Int

    private var iconColor: Color {
        switch collection.kind {
        case .library:       return .blue
        case .recentlyAdded: return .orange
        case .flagged:       return .red
        case .unread:        return .blue
        case .trash:         return .secondary
        case .smart:         return .purple
        default:             return .accentColor
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: collection.icon)
                .foregroundColor(iconColor)
                .frame(width: 16, alignment: .center)
            Text(collection.name)
                .lineLimit(1)
            Spacer()
            if count > 0 {
                Text("\(count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Color(NSColor.quaternaryLabelColor).opacity(0.5))
                    .clipShape(Capsule())
            }
        }
        .contentShape(Rectangle())
    }
}
