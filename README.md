# Domain Extractor

A Flutter Android application that extracts URLs and domain names from local `.txt` and `.py` files and folders.

## Features

- Select individual files, multiple files, or entire folders.
- Recursively scan folders for `.txt` and `.py` files.
- Extract `http://` and `https://` URLs with subdomains, ports, paths, query parameters, and fragments.
- Extract bare domain names (including multi-level public suffixes).
- De-duplicate URLs and domains (case-insensitive with safe normalization).
- Search and filter results (All / URLs / Domains).
- Copy individual results, visible results, all URLs, or all domains.
- Export results to TXT or CSV with selectable scope.
- Dark, Light, and System theme support.

## Built With

- Flutter 3.50.1 / Dart 3.14.0
- Material 3 (`material_ui`)
- `file_picker`, `share_plus`, `shared_preferences`

## Package

- Package ID: `com.sangpyi.domainextractor`
- App name: Domain Extractor
