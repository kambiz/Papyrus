# Building Papers Modern

## Quick build (Terminal)

```bash
cd Papyrus
chmod +x build.sh
./build.sh
```

This produces `build/Papyrus.app` and `Papyrus_app.zip`.

## Manual Xcode build

1. Open `Papyrus.xcodeproj` in Xcode 15+
2. Select scheme **Papyrus** → **My Mac**
3. Press **⌘R** to run, or **⌘⇧B** to build

## Requirements

| | |
|---|---|
| macOS | 14.0 Sonoma or later |
| Xcode | 15.0 or later |
| Architecture | Apple Silicon (arm64) or Intel x86_64 |

## If macOS blocks the app

Because the binary is ad-hoc signed (not notarized), Gatekeeper may quarantine it:

```bash
xattr -cr build/Papyrus.app
open build/Papyrus.app
```

## What's new in this version

### Automatic metadata lookup on PDF import

When you drop a PDF (or choose one via File → Import), the app now:

1. **Extracts text** from the first 3 pages of the PDF
2. **Detects a DOI** using regex (handles `doi:`, `DOI:`, and `https://doi.org/` prefixes)
3. **Detects a PubMed ID** if no DOI is found
4. **Queries CrossRef** (`api.crossref.org`) — free, no API key needed
5. **Queries PubMed** E-utilities as a fallback
6. **Title-searches CrossRef & PubMed** if no DOI/PMID is embedded
7. **Populates** title, all authors, journal, year, volume, issue, pages, abstract, keywords, DOI, and citekey automatically

The Import sheet shows live per-file progress with a status for each PDF:
- 🔄 Looking up metadata…
- ✅ Matched via DOI: 10.xxxx/…
- ✅ Matched via PubMed ID: 12345678
- ✅ Matched via title search
- ⚠️ No metadata found — added as stub
