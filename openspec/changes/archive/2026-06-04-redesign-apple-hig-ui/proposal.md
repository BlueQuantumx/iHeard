## Why

The current iHeard UI suffers from inconsistent design language: mixed Chinese/English strings, ad-hoc component layouts, no visual distinction between "monitoring active" (audio capture running, waiting for a track) and "actively recording a track," and a monolithic toolbar control that conflates library selection, recording start/stop, and status display into a single view. The app also lacks an Inspector panel for viewing and editing recording metadata — a standard macOS pattern. A full redesign aligned with Apple's Human Interface Guidelines will make the app feel native, professional, and intuitive.

## What Changes

- **Redesign the main window layout** to follow Apple HIG: three-column `NavigationSplitView` (sidebar → content → inspector) with `.unifiedCompact` toolbar style
- **Redesign the Home/Now Playing view** to prominently display current system audio playback info (artwork, title, artist, album, progress bar, source app) with a clear card-based layout following Apple Music visual conventions
- **Introduce distinct monitoring vs. recording states** with separate visual indicators: monitoring state (listening for tracks, shown as a subtle animated badge) vs. recording state (actively capturing a track, shown with a red recording indicator, elapsed timer, and file name) — these are fundamentally different states that the current UI conflates
- **Redesign the toolbar** to contain three distinct, clearly separated controls: (1) Start/Stop Monitoring toggle button, (2) Library picker menu, (3) "Open Library Folder" button — each with proper SF Symbols and contextual states
- **Add an Inspector panel** (third column of `NavigationSplitView`) that shows editable metadata for a selected recording: title, artist, album, source app, duration, file size, sample rate, channels, file path — with inline editing and save functionality that also re-embeds metadata into the .m4a file
- **Unify all UI strings to English** for consistency across the entire app
- **Redesign the Library view** with a proper `Table` following macOS table conventions, selection-driven Inspector, context menus, and keyboard shortcuts
- **Move Settings to a dedicated macOS Settings window** (`Settings` scene) following the standard macOS Settings pattern with tabbed sections
- **Add proper empty states, loading states, and error presentations** using Apple-recommended patterns (`ContentUnavailableView`, system alerts)

## Capabilities

### New Capabilities
- `now-playing-view`: Redesigned main view showing current system audio playback info with artwork, metadata, progress bar, and source app — following Apple HIG card layout conventions
- `monitoring-status`: Visual state system distinguishing "monitoring idle" (audio capture running, no track detected) from "recording" (actively capturing a track), with distinct indicators, colors, and animations
- `toolbar-controls`: Redesigned toolbar with three separate controls — Start/Stop Monitoring button, Library picker, and Open Library Folder button — each with proper states and SF Symbols
- `inspector-panel`: Third-column Inspector view displaying editable metadata for a selected recording (title, artist, album, source, technical info), with inline editing, save, and file actions
- `library-management-view`: Redesigned Library table view with proper macOS table patterns, selection binding to Inspector, context menus, and keyboard shortcuts
- `settings-window`: Settings moved to a dedicated macOS Settings window with tabbed sections (Libraries, Format Info)

### Modified Capabilities

## Impact

- **Views**: All 6 existing view files (`ContentView`, `HomeView`, `RecordingsList`, `RecordingControls`, `NowPlayingDisplay`, `SettingsView`) will be significantly rewritten or replaced
- **ViewModel**: `RecordingViewModel` (419 lines, monolithic) will be refactored — split into `MonitoringViewModel` and `LibraryViewModel` for separation of concerns; new `@Published` properties for monitoring state, inspector selection, and toolbar state
- **Models**: `Recording` model unchanged structurally but Inspector editing flow will need metadata re-embedding into .m4a files via `AudioEncoder`
- **App entry point**: `iHeardApp.swift` will need a `Settings` scene for the new settings window
- **Services**: `MonitorSession` needs to expose `isRecordingTrack` (distinct from `isMonitoring`) to support the monitoring vs. recording state distinction
- **No new dependencies**: All changes use stock SwiftUI, AppKit, and SwiftData — no third-party packages
- **Localization**: All Chinese strings replaced with English; consider adding `Localizable.strings` for future i18n
- **Minimum deployment target**: Remains macOS 14.2+ (Sonoma); can leverage `ContentUnavailableView` and three-column `NavigationSplitView`
