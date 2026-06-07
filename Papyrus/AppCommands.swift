import SwiftUI

// MARK: - App Commands

struct AppCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Import PDF…") {
                // Trigger via NotificationCenter since FocusedValues
                // can be unreliable in menu commands
                NotificationCenter.default.post(name: .showImport, object: nil)
            }
            .keyboardShortcut("i", modifiers: [.command, .shift])

            Button("Export Library…") {}
                .keyboardShortcut("e", modifiers: [.command, .shift])
        }

        CommandGroup(after: .pasteboard) {
            Divider()
            Button("Magic Citations…") {
                NotificationCenter.default.post(name: .showCitations, object: nil)
            }
            .keyboardShortcut("k", modifiers: [.control])
            Divider()
        }

        CommandGroup(after: .toolbar) {
            Divider()
            Button("Toggle Sidebar") {
                NotificationCenter.default.post(name: .toggleSidebar, object: nil)
            }
            .keyboardShortcut("s", modifiers: [.command, .control])

            Button("Toggle Inspector") {
                NotificationCenter.default.post(name: .toggleInspector, object: nil)
            }
            .keyboardShortcut("i", modifiers: [.command, .control])

            Divider()
            Button("List View")     { NotificationCenter.default.post(name: .setDisplayMode, object: LibraryDisplayMode.list) }
                .keyboardShortcut("1", modifiers: [.command])
            Button("Grid View")     { NotificationCenter.default.post(name: .setDisplayMode, object: LibraryDisplayMode.grid) }
                .keyboardShortcut("2", modifiers: [.command])
            Button("Table View")    { NotificationCenter.default.post(name: .setDisplayMode, object: LibraryDisplayMode.metadata) }
                .keyboardShortcut("3", modifiers: [.command])
        }

        CommandMenu("Paper") {
            Button("Mark as Read/Unread") {
                NotificationCenter.default.post(name: .toggleRead, object: nil)
            }
            .keyboardShortcut("u", modifiers: [.command])

            Button("Flag / Unflag") {
                NotificationCenter.default.post(name: .toggleFlag, object: nil)
            }
            .keyboardShortcut("l", modifiers: [.command, .shift])

            Divider()

            Button("Open in Reader") {
                NotificationCenter.default.post(name: .openInReader, object: nil)
            }
            .keyboardShortcut(.return, modifiers: [.command])

            Divider()

            Button("Copy Citation (APA)") {
                NotificationCenter.default.post(name: .copyCitation, object: CitationStyle.apa)
            }
            .keyboardShortcut("c", modifiers: [.command, .option])

            Button("Copy BibTeX") {
                NotificationCenter.default.post(name: .copyCitation, object: CitationStyle.bibtex)
            }
            .keyboardShortcut("b", modifiers: [.command, .option])

            Divider()

            Button("Move to Trash") {
                NotificationCenter.default.post(name: .moveToTrash, object: nil)
            }
            .keyboardShortcut(.delete, modifiers: [.command])
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let showImport      = Notification.Name("showImport")
    static let showCitations   = Notification.Name("showCitations")
    static let toggleSidebar   = Notification.Name("toggleSidebar")
    static let toggleInspector = Notification.Name("toggleInspector")
    static let setDisplayMode  = Notification.Name("setDisplayMode")
    static let toggleRead      = Notification.Name("toggleRead")
    static let toggleFlag      = Notification.Name("toggleFlag")
    static let openInReader    = Notification.Name("openInReader")
    static let copyCitation    = Notification.Name("copyCitation")
    static let moveToTrash     = Notification.Name("moveToTrash")
}
