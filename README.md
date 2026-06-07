# Papyrus

**A native macOS reference manager inspired by Papers 3 — rebuilt for Apple Silicon with SwiftUI.**

Papyrus brings back the Papers 3 experience that researchers loved: a fast, local, three-panel library with a native PDF reader, automatic metadata lookup, smart collections, and one-click citations — without subscriptions or web wrappers.

---

## Screenshots

> Three-panel layout: Collections sidebar → Paper list → Inspector

```
┌─────────────────┬──────────────────────────┬──────────────────────┐
│  LIBRARY        │  All Papers (10)          │  Overview            │
│  ─────────────  │  ─────────────────────── │  ─────────────────── │
│  All Papers 10  │  ● Attention Is All You… │  Attention Is All    │
│  Recently Added │    Vaswani et al.         │  You Need            │
│  Flagged      3 │    NeurIPS · 2017    ★★★★★│                      │
│  Unread       6 │  ○ BERT: Pre-training…   │  Authors             │
│  Trash          │    Devlin, Chang          │  Ashish Vaswani      │
│  ─────────────  │    NAACL · 2019      ★★★★ │  Noam Shazeer        │
│  COLLECTIONS    │  ● Generative Advers…    │                      │
│  ML Basics    5 │    Goodfellow et al.      │  Journal             │
│  NLP Papers   3 │    NeurIPS · 2014    ★★★★★│  NeurIPS 2017        │
│  To Read      6 │                           │                      │
│  ⚙ Smart Col.  │                           │  Citekey             │
│                 │                           │  Vaswani2017  [copy] │
└─────────────────┴──────────────────────────┴──────────────────────┘
```

---

## Features

### Library
- **Three-panel layout** — Collections sidebar, paper list, inspector panel
- **Three display modes** — List, Grid, and Metadata table view
- **Sort** by title, author, journal, year, date added, date modified, or rating
- **Star ratings** (0–5), color labels (7 colors), read/unread state, flags
- **Full-text search** across title, author, abstract, keywords, and tags
- **Drag & drop** PDF import with automatic metadata resolution

### Automatic Metadata Lookup
When you import a PDF, Papyrus automatically:
1. Extracts text from the first 3 pages using PDFKit
2. Detects an embedded **DOI** (handles `doi:`, `https://doi.org/`, and plain `10.xxxx/` patterns)
3. Detects an embedded **PubMed ID**
4. Queries **CrossRef** (`api.crossref.org`) — free, no API key required
5. Falls back to **PubMed E-utilities** if CrossRef has no match
6. Falls back to **title-based search** on both services
7. Populates title, authors, journal, year, volume, issue, pages, abstract, keywords, DOI, and citekey automatically

### Collections
- **System collections** — All Papers, Recently Added, Flagged, Unread, Trash
- **Manual collections** — create folders, add papers by drag or context menu
- **Smart collections** — rule-based filters (keyword, author, year, rating, read state) with AND/OR logic

### Inspector Panel
Five tabs per paper:
- **Overview** — all bibliographic metadata, DOI link, citekey with one-click copy, star rating, color label
- **Keywords & Tags** — inline chip editor, add/remove without leaving the panel
- **Notes** — freeform per-paper notes
- **Related** — automatically surfaces related papers by shared keywords, journal, or authors
- **Citations** — formatted output in 10 styles with one-click clipboard copy

### PDF Reader
- Native **PDFKit**-based reader — no Electron, no web views
- Annotation tools: **highlight**, **underline**, **note**, **freehand** with color picker
- Annotations panel listing all marks with page numbers
- Zoom controls, page navigation, full-screen reading mode
- Read/unread toggle and star rating in the reader status bar

### Unified Search
- Search across **PubMed, arXiv, Google Scholar, Web of Science, Scopus, IEEE Xplore, ACM, CrossRef** from one interface
- Toggle individual sources on/off per query
- Expandable abstracts inline
- **Add to Library** with one click from any search result

### Magic Citations (`⌃K`)
- Fuzzy-search your library and copy any citation style in one keystroke
- Supports **APA, MLA, Chicago, Vancouver, Harvard, IEEE, Nature, Science, ACS, BibTeX**

---

## Requirements

| | |
|---|---|
| **macOS** | 14.0 Sonoma or later |
| **Xcode** | 15.0 or later |
| **Architecture** | Apple Silicon (arm64) or Intel x86_64 |
| **Swift** | 5.9+ |
| **Dependencies** | None — uses only Apple system frameworks |

---

## Building

### Option A — Terminal (one command)

```bash
git clone https://github.com/yourusername/Papyrus.git
cd Papyrus
chmod +x build.sh && ./build.sh
open build/Papyrus.app
```

### Option B — Xcode

```bash
git clone https://github.com/yourusername/Papyrus.git
open Papyrus/Papyrus.xcodeproj
```

1. Select scheme **Papyrus → My Mac**
2. Press **⌘R**

### If macOS blocks the app (unsigned binary)

```bash
xattr -cr build/Papyrus.app
open build/Papyrus.app
```

---

## Project Structure

```
Papyrus/
├── Papyrus.xcodeproj/
│   └── project.pbxproj
├── Papyrus/
│   ├── PapyrusApp.swift              # @main entry point, Scene setup
│   ├── AppCommands.swift             # Menu bar commands (File, Paper, View)
│   ├── Papyrus.entitlements          # Sandbox + file access + network
│   ├── Assets.xcassets/              # App icon (all sizes) + accent color
│   ├── Models/
│   │   └── Models.swift              # Paper, Author, Collection, Annotation,
│   │                                 #   SmartFilter, CitationStyle, ImportResult
│   ├── ViewModels/
│   │   ├── LibraryStore.swift        # @MainActor data store — CRUD, filtering,
│   │   │                             #   sorting, citations, PDF import pipeline
│   │   └── AppState.swift            # Navigation mode, inspector tab, sheet flags
│   ├── Services/
│   │   └── MetadataLookupService.swift  # PDF→DOI→CrossRef/PubMed lookup (actor)
│   └── Views/
│       ├── ContentView.swift         # Root NavigationSplitView + toolbar
│       ├── SidebarView.swift         # Left column: collections list
│       ├── Sheets.swift              # Import, NewCollection, SmartCollection,
│       │                             #   MagicCitations, About, Settings sheets
│       ├── Library/
│       │   └── LibraryListView.swift # List / Grid / Table modes + context menus
│       ├── Inspector/
│       │   └── InspectorView.swift   # 5-tab metadata inspector
│       ├── Reader/
│       │   └── PDFReaderView.swift   # PDFKit reader + annotations
│       └── Search/
│           └── UnifiedSearchView.swift  # Multi-database search UI
├── build.sh                          # One-command build script
└── README.md
```

---

## Keyboard Shortcuts

| Action | Shortcut |
|--------|----------|
| Magic Citations | `⌃K` |
| Import PDF | `⌘⇧I` |
| Open in Reader | `⌘↩` |
| Mark as Read/Unread | `⌘U` |
| Flag / Unflag | `⌘⇧L` |
| Copy APA Citation | `⌘⌥C` |
| Copy BibTeX | `⌘⌥B` |
| Move to Trash | `⌘⌫` |
| Toggle Sidebar | `⌃⌘S` |
| Toggle Inspector | `⌃⌘I` |
| List View | `⌘1` |
| Grid View | `⌘2` |
| Table View | `⌘3` |

---

## Roadmap

- [ ] Persist annotations to PDF file (PDFKit write-back)
- [ ] Wire up live CrossRef/PubMed API calls in Unified Search (currently returns demo data)
- [ ] BibTeX / RIS file import parser
- [ ] iCloud sync via CloudKit
- [ ] macOS Sequoia AI summarization integration
- [ ] System Service for Magic Citations in any app (like Papers 3's original cite-while-you-write)

---

## Contributing

Pull requests welcome. Please open an issue first for significant changes.

1. Fork the repo
2. Create a feature branch: `git checkout -b feature/my-feature`
3. Commit: `git commit -m 'Add my feature'`
4. Push: `git push origin feature/my-feature`
5. Open a Pull Request

---

## License

MIT License — see [LICENSE](LICENSE) for details.

This is a clean-room reimplementation. No code or assets from the original Papers application are included.
