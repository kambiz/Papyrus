import SwiftUI

// MARK: - New Collection Sheet

struct NewCollectionSheet: View {
    @EnvironmentObject var store: LibraryStore
    @Environment(\.dismiss) var dismiss
    @State private var name = ""

    var body: some View {
        VStack(spacing: 20) {
            Text("New Collection").font(.headline)

            HStack {
                Image(systemName: "folder.fill").foregroundColor(.accentColor)
                TextField("Collection Name", text: $name)
                    .textFieldStyle(.roundedBorder).frame(width: 240)
            }

            HStack(spacing: 12) {
                Button("Cancel") { dismiss() }.keyboardShortcut(.escape)
                Button("Create") {
                    let n = name.trimmingCharacters(in: .whitespaces)
                    if !n.isEmpty { store.addCollection(name: n) }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                .keyboardShortcut(.return)
            }
        }
        .padding(24).frame(width: 320)
    }
}

// MARK: - Smart Collection Sheet

struct SmartCollectionSheet: View {
    @EnvironmentObject var store: LibraryStore
    @Environment(\.dismiss) var dismiss
    @State private var name = ""
    @State private var matchAll = true
    @State private var rules: [SmartFilter.FilterRule] = [
        SmartFilter.FilterRule(field: .keyword, op: .contains, value: "")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Smart Collection").font(.headline)

            HStack {
                Image(systemName: "gearshape.fill").foregroundColor(.purple)
                TextField("Collection Name", text: $name).textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Match")
                    Picker("", selection: $matchAll) {
                        Text("All").tag(true)
                        Text("Any").tag(false)
                    }
                    .pickerStyle(.menu).frame(width: 70)
                    Text("of the following rules:")
                }
                .font(.system(size: 13))

                ForEach($rules) { $rule in
                    SmartRuleRow(rule: $rule) {
                        rules.removeAll { $0.id == rule.id }
                    }
                }

                Button {
                    rules.append(SmartFilter.FilterRule(field: .keyword, op: .contains, value: ""))
                } label: {
                    Label("Add Rule", systemImage: "plus.circle").font(.system(size: 12))
                }
                .buttonStyle(.borderless).foregroundColor(.accentColor)
            }

            HStack(spacing: 12) {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.escape)
                Button("Create") {
                    let n = name.trimmingCharacters(in: .whitespaces)
                    if !n.isEmpty {
                        store.addCollection(name: n, kind: .smart,
                                            smartFilter: SmartFilter(rules: rules, matchAll: matchAll))
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                .keyboardShortcut(.return)
            }
        }
        .padding(24).frame(width: 420)
    }
}

struct SmartRuleRow: View {
    @Binding var rule: SmartFilter.FilterRule
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Picker("", selection: $rule.field) {
                ForEach(SmartFilter.FilterRule.FilterField.allCases, id: \.self) { f in
                    Text(f.rawValue.capitalized).tag(f)
                }
            }
            .frame(width: 100)

            Picker("", selection: $rule.op) {
                ForEach(SmartFilter.FilterRule.FilterOperator.allCases, id: \.self) { o in
                    Text(o.rawValue).tag(o)
                }
            }
            .frame(width: 110)

            if rule.op != .isTrue && rule.op != .isFalse {
                TextField("Value", text: $rule.value).textFieldStyle(.roundedBorder)
            }

            Button { onRemove() } label: {
                Image(systemName: "minus.circle.fill").foregroundColor(.red)
            }
            .buttonStyle(.plain)
        }
        .font(.system(size: 12))
    }
}

// MARK: - Citation Picker (Magic Citations)

struct CitationPickerSheet: View {
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var query = ""
    @State private var style: CitationStyle = .apa

    private var filtered: [Paper] {
        if query.isEmpty { return Array(store.allPapers.prefix(20)) }
        let q = query.lowercased()
        return store.allPapers.filter {
            $0.title.lowercased().contains(q) ||
            $0.authorsString.lowercased().contains(q) ||
            $0.citeKey.lowercased().contains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Image(systemName: "sparkles").foregroundColor(.accentColor)
                Text("Magic Citations").font(.headline)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding()

            Divider()

            HStack(spacing: 8) {
                Picker("Style", selection: $style) {
                    ForEach(CitationStyle.allCases, id: \.self) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                .frame(width: 130)

                HStack {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("Search papers…", text: $query).textFieldStyle(.plain)
                }
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .padding(.horizontal, 12).padding(.vertical, 8)

            Divider()

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filtered) { paper in
                        CitationRow(paper: paper, style: style)
                        Divider()
                    }
                }
            }
            .frame(height: 300)

            Divider()

            Text("Click Copy next to any paper to copy its citation.")
                .font(.system(size: 11)).foregroundColor(.secondary).padding(8)
        }
        .frame(width: 500)
    }
}

struct CitationRow: View {
    @EnvironmentObject var store: LibraryStore
    let paper: Paper
    let style: CitationStyle
    @State private var copied = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(paper.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Text(paper.shortCitation).font(.system(size: 11)).foregroundColor(.secondary)
            }
            Spacer()
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(store.citation(for: paper, style: style), forType: .string)
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
            } label: {
                Label(copied ? "Copied!" : "Copy",
                      systemImage: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 11))
                    .foregroundColor(copied ? .green : .accentColor)
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .contentShape(Rectangle())
    }
}

// MARK: - Import Sheet

struct ImportSheet: View {
    @EnvironmentObject var store: LibraryStore
    @Environment(\.dismiss) var dismiss
    @State private var isDropTargeted = false
    @State private var phase: Phase = .picking

    enum Phase { case picking, importing, done }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Image(systemName: "doc.badge.plus")
                    .font(.system(size: 18)).foregroundColor(.accentColor)
                Text("Add Papers").font(.headline)
                Spacer()
            }
            .padding([.horizontal, .top], 20).padding(.bottom, 14)

            Divider()

            switch phase {
            case .picking:             pickingView
            case .importing, .done:    progressView
            }
        }
        .frame(width: 480)
        .onReceive(store.$isImporting) { importing in
            if !importing && phase == .importing { phase = .done }
        }
    }

    // MARK: Picking Phase

    private var pickingView: some View {
        VStack(spacing: 16) {
            dropZone

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("IMPORT REFERENCES FROM FILE")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color(NSColor.tertiaryLabelColor)).kerning(0.5)
                HStack(spacing: 8) {
                    ForEach(["BibTeX (.bib)", "RIS (.ris)", "EndNote XML", "PubMed XML"], id: \.self) { fmt in
                        Button(fmt) {}
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.escape)
            }
        }
        .padding(20)
    }

    private var dropZone: some View {
        RoundedRectangle(cornerRadius: 12)
            .strokeBorder(
                isDropTargeted ? Color.accentColor : Color(NSColor.separatorColor),
                style: StrokeStyle(lineWidth: 2, dash: [6])
            )
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isDropTargeted
                          ? Color.accentColor.opacity(0.06)
                          : Color(NSColor.controlBackgroundColor).opacity(0.5))
            )
            .frame(height: 150)
            .overlay {
                VStack(spacing: 10) {
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.system(size: 32))
                        .foregroundColor(isDropTargeted ? .accentColor : Color(NSColor.quaternaryLabelColor))
                    Text("Drop PDF files here")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(isDropTargeted ? .accentColor : .primary)
                    Text("Metadata fetched automatically from CrossRef & PubMed")
                        .font(.system(size: 11)).foregroundColor(.secondary)
                    Button("Choose Files…") { openFilePicker() }
                        .buttonStyle(.bordered).controlSize(.small)
                }
            }
            .onDrop(of: ["public.file-url", "com.adobe.pdf"],
                    isTargeted: $isDropTargeted) { providers in
                handleDrop(providers)
            }
    }

    // MARK: Progress Phase

    private var progressView: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                HStack {
                    Text(phase == .done ? "Import Complete" : "Looking up metadata…")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("\(doneCount) / \(store.importItems.count)")
                        .font(.system(size: 12)).foregroundColor(.secondary)
                }
                ProgressView(value: store.importProgress).progressViewStyle(.linear)
            }
            .padding(16)

            Divider()

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(store.importItems) { item in
                        ImportProgressRow(item: item)
                        Divider().padding(.leading, 44)
                    }
                }
            }
            .frame(maxHeight: 280)

            Divider()

            HStack {
                if phase == .done {
                    let matched = store.importItems.filter {
                        if case .done(let r) = $0.state { return r.isSuccess }
                        return false
                    }.count
                    Label("\(matched) of \(store.importItems.count) auto-matched",
                          systemImage: "checkmark.circle.fill")
                        .font(.system(size: 12)).foregroundColor(.secondary)
                }
                Spacer()
                Button(phase == .done ? "Done" : "Cancel") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .disabled(phase == .importing)
            }
            .padding(16)
        }
    }

    private var doneCount: Int {
        store.importItems.filter {
            if case .done    = $0.state { return true }
            if case .failed  = $0.state { return true }
            return false
        }.count
    }

    // MARK: Helpers

    private func openFilePicker() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = true
        panel.begin { response in
            guard response == .OK, !panel.urls.isEmpty else { return }
            phase = .importing
            store.importPDFs(from: panel.urls)
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        var urls: [URL] = []
        let group = DispatchGroup()
        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, _ in
                if let data = item as? Data,
                   let url = URL(dataRepresentation: data, relativeTo: nil) {
                    urls.append(url)
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            guard !urls.isEmpty else { return }
            phase = .importing
            store.importPDFs(from: urls)
        }
        return true
    }
}

// MARK: - Import Progress Row

struct ImportProgressRow: View {
    let item: ImportItem

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if case .lookingUp = item.state {
                    ProgressView().scaleEffect(0.7).frame(width: 20, height: 20)
                } else {
                    Image(systemName: item.state.icon)
                        .font(.system(size: 14))
                        .foregroundColor(item.state.color)
                        .frame(width: 20, height: 20)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                if let paper = item.paper,
                   !paper.title.isEmpty,
                   paper.title != item.url.deletingPathExtension().lastPathComponent {
                    Text(paper.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    Text(item.url.lastPathComponent).font(.system(size: 10)).foregroundColor(.secondary).lineLimit(1)
                } else {
                    Text(item.url.deletingPathExtension().lastPathComponent)
                        .font(.system(size: 12, weight: .semibold)).lineLimit(1)
                }
                Text(item.state.label)
                    .font(.system(size: 11)).foregroundColor(item.state.color).lineLimit(1)
            }

            Spacer()

            if let paper = item.paper, let year = paper.year {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(paper.authorsString).font(.system(size: 10)).foregroundColor(.secondary).lineLimit(1)
                    Text(String(year)).font(.system(size: 10)).foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
    }
}

// MARK: - About Sheet

struct AboutSheet: View {
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 52)).foregroundColor(.accentColor)
            Text("Papers").font(.system(size: 22, weight: .bold))
            Text("Version 3.0 — Modern Edition").font(.system(size: 13)).foregroundColor(.secondary)
            Text("A faithful recreation of the Papers 3 experience, rebuilt for Apple Silicon.")
                .font(.system(size: 12)).foregroundColor(.secondary)
                .multilineTextAlignment(.center).frame(maxWidth: 260)
            Divider()
            Button("Close") { dismiss() }.keyboardShortcut(.escape)
        }
        .padding(32).frame(width: 320)
    }
}

// MARK: - Settings View

struct SettingsView: View {
    @EnvironmentObject var store: LibraryStore
    @AppStorage("defaultCitationStyle") var defaultCitationStyle = CitationStyle.apa.rawValue
    @AppStorage("openPDFOnImport")       var openPDFOnImport      = false
    @AppStorage("markReadOnOpen")        var markReadOnOpen        = true
    @AppStorage("showAbstractInList")    var showAbstractInList    = false

    var body: some View {
        TabView {
            Form {
                Toggle("Open PDF when importing",           isOn: $openPDFOnImport)
                Toggle("Mark as read when opening Reader",  isOn: $markReadOnOpen)
                Toggle("Show abstract in list view",        isOn: $showAbstractInList)
            }
            .formStyle(.grouped)
            .tabItem { Label("General", systemImage: "gearshape") }

            Form {
                Picker("Default Style", selection: $defaultCitationStyle) {
                    ForEach(CitationStyle.allCases, id: \.self) { s in
                        Text(s.rawValue).tag(s.rawValue)
                    }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("Citations", systemImage: "quote.opening") }
        }
        .frame(width: 380, height: 240)
        .padding()
    }
}
