## Purpose

The Settings Window provides library management and app information in a separate macOS Settings scene, accessible via `⌘,` or the app menu.

## Requirements

### Requirement: Settings is a separate macOS Settings window
The app SHALL provide a `Settings` scene in `iHeardApp.swift` that opens as a standard macOS Settings window. Settings SHALL be accessible via the app menu (`iHeard → Settings…`) and the `⌘,` keyboard shortcut. Settings SHALL NOT appear in the sidebar.

#### Scenario: Open Settings window
- **WHEN** the user presses `⌘,` or selects `iHeard → Settings…` from the menu bar
- **THEN** a separate Settings window SHALL open with tabbed sections

#### Scenario: Settings is not in sidebar
- **WHEN** the main window sidebar is displayed
- **THEN** the sidebar SHALL contain only "Home" and "Library" items — no "Settings" item

### Requirement: Settings has Libraries tab
The Settings window SHALL have a "Libraries" tab (SF Symbol `books.vertical`) that provides library management: create new library, select active library, change library directory, and delete library.

#### Scenario: Create a new library
- **WHEN** the user clicks the "+" button in the Libraries tab
- **THEN** a sheet SHALL appear prompting for a library name, and after entering a name and clicking "Create", an `NSOpenPanel` SHALL open for directory selection

#### Scenario: Change active library
- **WHEN** the user clicks "Select" on a non-active library
- **THEN** that library SHALL become the active library and the UI SHALL update

#### Scenario: Change library directory
- **WHEN** the user clicks "Change Directory" on a library
- **THEN** an `NSOpenPanel` SHALL open for selecting a new directory, and the library's path SHALL update

#### Scenario: Delete a library
- **WHEN** the user clicks the delete button on a library
- **THEN** a confirmation dialog SHALL appear, and upon confirmation, the library SHALL be removed from SwiftData (files on disk are NOT deleted)

### Requirement: Settings has About tab
The Settings window SHALL have an "About" tab (SF Symbol `info.circle`) that displays: app name and version, file format information ("Recordings are saved as Apple Lossless (.m4a) audio files"), and audio technical details.

#### Scenario: About tab displays app info
- **WHEN** the user opens the About tab
- **THEN** the app name "iHeard", version number, and file format description SHALL be displayed

### Requirement: All UI strings in English
All user-facing strings throughout the app SHALL be in English. This includes: sidebar labels, toolbar labels, button titles, alert messages, empty state text, section headers, form field labels, context menu items, and tooltips.

#### Scenario: No Chinese strings in UI
- **WHEN** any view in the app is displayed
- **THEN** all visible text SHALL be in English — no Chinese characters SHALL appear in the UI
