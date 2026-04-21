# Snag

A dual-platform iOS/watchOS app for capturing voice notes and routing them to the right place. Speak a thought on your watch or phone, then send it to Reminders, Calendar, Apple Notes, Reflect, or a personal health log — no third-party dependencies, Apple frameworks only.

## Platform Requirements

- iOS 17.0+
- watchOS 11.0+
- Xcode 16+
- iCloud account (for CloudKit sync on iOS)

## Features

### Snags (Quick Notes)

- Record a thought via speech-to-text on iOS or watchOS dictation
- Set a reminder (1 hour, 3 hours, or tomorrow at 9 AM)
- Link a snag to a person in your contact list
- Send a snag to:
  - **Apple Reminders** — choose a list
  - **Calendar** — pick a date, time, and calendar
  - **Reflect** — appended to your daily note
  - **Apple Notes** — routed into a structured person note
  - **Health log** — timestamped entry for yourself or someone else

### Listen (Audio Recordings)

- Record audio up to 10 minutes; auto-stops at the limit
- Pause and resume during recording
- Automatic post-recording transcription via `SFSpeechRecognizer`
- Edit the transcript and title after recording
- Delete audio while preserving transcript and metadata
- Playback with scrubber and time display

### People

- Maintain a list of contacts with display names and aliases
- Auto-link snags to a person when their name is mentioned
- Route snag text into structured Apple Notes sections: Facts, Recommendations, Follow Up, Gift Ideas, Free Notes
- Keyword-based routing determines the correct section automatically
- Copy formatted content to clipboard for manual paste (no public Notes API exists)

### Watch App

- Dictate snags via the system Quickboard
- Review and set reminders before saving
- Swipe to delete (syncs deletion back to iOS)
- Send a daily summary email of all snags via Resend

### Sync

- WatchConnectivity syncs snags bidirectionally between iOS and watchOS
- Deletions propagate in both directions
- Deduplication on receive; outbound payloads are queued until the session activates

## Build & Test

The Xcode project is generated from `project.yml` using [XcodeGen](https://github.com/yonaskolb/XcodeGen). After editing `project.yml`, regenerate:

```bash
xcodegen generate
```

Build:

```bash
xcodebuild -scheme "Snag iOS" build
xcodebuild -scheme "Snag Watch App" build
```

Run all tests:

```bash
xcodebuild -scheme "Snag iOS" test
```

Run a specific test class:

```bash
xcodebuild test -scheme "Snag iOS" -only-testing:SnagTests/ListenItemTests
```

## Project Structure

```
Snag/
├── Shared/                     # Models and services shared by iOS + watchOS
│   ├── SnagItem.swift          # Quick note model
│   ├── ListenItem.swift        # Audio recording model
│   ├── PersonReference.swift   # Contact model for person-linked notes
│   ├── SnagContainer.swift     # SwiftData stack (CloudKit on iOS, disabled on watchOS)
│   ├── PersonMatcher.swift     # Name detection and matching in snag text
│   ├── PersonNoteService.swift # Protocol for Apple Notes operations
│   └── PersonNoteSectionRouter.swift  # Keyword-based routing to note sections
│
├── SnagiOSApp/                 # iOS app
│   ├── SnagApp_iOS.swift       # Entry point; two-tab layout
│   ├── iOSContentView.swift    # Snags list
│   ├── iOSRecordingView.swift  # Two-phase record → review flow
│   ├── SnagActionSheet.swift   # Edit and route snag to external destinations
│   ├── PeopleListView.swift    # Contact management
│   ├── PersonDetailView.swift  # Person detail with linked snags
│   ├── PersonPickerView.swift  # Link snag to a person
│   ├── ListenListView.swift    # Recordings browser
│   ├── ListenDetailView.swift  # Playback and transcript editor
│   ├── ListenRecordingView.swift  # Full-screen recording UI
│   ├── HealthLogSheet.swift    # Multi-step health log workflow
│   ├── iOSSpeechRecognizer.swift   # Real-time speech-to-text
│   ├── ListenRecorder.swift    # Audio file recording state machine
│   ├── ListenTranscriber.swift # Post-recording transcription
│   ├── ListenAudioPlayer.swift # Playback controls
│   ├── EventKitManager.swift   # Reminders and Calendar integration
│   ├── AppleNotesPersonNoteService.swift  # Concrete PersonNoteService for iOS
│   ├── HealthLogService.swift  # Health log entry formatting
│   ├── iOSConnectivityManager.swift  # WatchConnectivity (iOS side)
│   └── ReflectService.swift    # Reflect.app API client
│
├── SnagWatchApp/               # watchOS app
│   ├── ContentView.swift       # Snags list with dictation
│   ├── RecordingView.swift     # Review and reminder picker after dictation
│   ├── WatchConnectivityManager.swift  # WatchConnectivity (watchOS side)
│   └── EmailService.swift      # Daily summary email via Resend
│
├── SnagTests/
│   └── ListenItemTests.swift   # Model, state machine, and persistence tests
│
├── SnagApp.swift               # watchOS @main; background refresh for daily email
├── project.yml                 # XcodeGen config
└── SDKStubs/                   # UIKit stubs for watchOS compilation
```

## Architecture

### Data Layer

SwiftData models with UUID-based references instead of SwiftData relationships. This avoids cross-container relationship complexity when running iOS and watchOS containers side by side.

- **SnagItem** — text, timestamp, optional reminder, optional person link, optional reminder date
- **ListenItem** — audio file reference, duration, transcript, transcript status
- **PersonReference** — display name, aliases, optional Apple Notes identifier

`SnagContainer` configures the stack differently per platform: iOS enables CloudKit, watchOS disables it to prevent save-time freezes.

### iOS App Flow

```
Tab 1 — Snags
iOSContentView
  └── iOSRecordingView     (record → live transcript → review)
  └── SnagActionSheet      (edit, link person, route to destination)
        ├── EventKitManager    (Reminders, Calendar)
        ├── ReflectService     (Reflect daily note)
        ├── AppleNotesPersonNoteService  (format + clipboard)
        └── HealthLogService   (health log entry)

Tab 2 — Listen
ListenListView
  └── ListenRecordingView  (record → save → auto-transcribe)
  └── ListenDetailView     (playback, transcript, edit)
```

### watchOS App Flow

```
ContentView (snags list)
  └── WKApplication.presentTextInputController  (system dictation)
  └── RecordingView  (review text + set reminder)
  └── WatchConnectivityManager  (sync to iOS)
```

### People and Notes

Snag has no direct read/write access to Apple Notes (no public API). The workflow uses:

1. **Template creation** — a `ShareLink` sends a pre-formatted note body to the share sheet; the user saves it to Notes manually.
2. **Append** — `PersonNoteSectionRouter` classifies the snag text by keyword, `AppleNotesPersonNoteService.prepareAppend()` formats it, and the result is copied to the clipboard. The user pastes into the note manually.

Section routing keywords:

| Section | Example keywords |
|---|---|
| Facts | birthday, anniversary, lives in, works at |
| Recommendations | recommend, restaurant, book, podcast, movie |
| Follow Up | ask, tell, call, remind, discuss, follow up |
| Gift Ideas | gift, present, idea for, buy for |
| Free Notes | (fallback) |

### Recording State Machine

`ListenRecorder` manages audio recording through explicit states:

```
idle → requestingPermission → recording ⇄ paused → stopped
```

Auto-stops at 600 seconds (10 minutes). On stop, `ListenTranscriber` runs transcription asynchronously and updates the `ListenItem` in place.

### Watch Sync

WatchConnectivity exchanges JSON-serializable dictionaries with two actions:

- `syncAdd` — sent from watch when a snag is created; iOS deduplicates by UUID
- `syncDelete` — sent in both directions when a snag is deleted

The watchOS manager queues outbound payloads until the session activates, then drains the queue.

## External Services

| Service | Purpose | Config |
|---|---|---|
| Reflect.app | Append to daily note | API key in `ReflectService.swift` |
| Resend | Daily summary email from watch | API key in `EmailService.swift` |
| Apple Notes | Person note storage | URL scheme only; no API |
| EventKit | Reminders and Calendar | Runtime permission |
| Speech framework | Transcription | Runtime permission |
| CloudKit | iOS snag sync across devices | iCloud account |

## Permissions Required

- **Microphone** — recording on iOS and watchOS
- **Speech Recognition** — live transcription during snag capture; post-recording transcription for Listen
- **Reminders** — saving snags as reminders
- **Calendars** — creating calendar events from snags
- **Notifications** — scheduled reminders

## Testing

Tests cover `ListenItem` model behavior and `ListenRecorder` constants:

- `TranscriptStatus` enum raw value persistence and round-trips
- Audio file URL derivation from filename
- Audio deletion semantics (clears file reference, preserves transcript and duration)
- `formatDuration` output for all edge cases
- SwiftData round-trip with an in-memory container
- FetchDescriptor sorting and deletion
