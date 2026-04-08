# Momentum — Smart Meeting & Task Tracker

An iOS app that proactively keeps you on top of every meeting, deadline, and task by pulling from your Gmail, iCalendar, Google Calendar, and automatically carving out focus time in your schedule.

---

## Features

| Feature | Description |
|---|---|
| **Calendar Sync** | Reads iCalendar (EventKit) and Google Calendar in real-time |
| **Gmail Detection** | Scans emails for meeting invites, Zoom/Meet links, and schedules |
| **Layered Reminders** | 1 day → 1 hour → 15 min → 5 min push notifications per event |
| **Proactive Coach** | Conflict detection, overdue alerts, and daily briefings |
| **Smart Scheduling** | Describe a task and Momentum finds & books focus blocks automatically |
| **NLP Task Entry** | "Finish report by Friday, 3 hours, high priority" — parsed automatically |
| **Working Hours** | Respects your configured work schedule when placing focus blocks |
| **Background Sync** | Silent background refresh keeps data current without opening the app |

---

## Requirements

- **Xcode 15+**
- **iOS 17+** target device or simulator
- A **Google Cloud Console** project with these APIs enabled:
  - Gmail API
  - Google Calendar API
  - Google Sign-In (OAuth 2.0)

---

## Setup

### 1. Clone & Open

```bash
git clone <this-repo>
cd ios-app
open Package.swift   # Opens in Xcode as a Swift Package
```

### 2. Google Cloud Console Setup

1. Go to [console.cloud.google.com](https://console.cloud.google.com)
2. Create a new project (e.g., "Momentum")
3. Enable **Gmail API** and **Google Calendar API**
4. Go to **APIs & Services → Credentials → Create Credentials → OAuth client ID**
5. Select **iOS** as the application type
6. Enter your Bundle ID (e.g., `com.yourname.momentum`)
7. Download the `GoogleService-Info.plist`

### 3. Configure the App

**a) Replace placeholder Client ID**

In `GoogleAuthService.swift`:
```swift
enum GoogleConfig {
    static let clientID = "YOUR_GOOGLE_CLIENT_ID.apps.googleusercontent.com"
    //                     ^^^^^ Replace this
}
```

**b) Add GoogleService-Info.plist**

Drag `GoogleService-Info.plist` into your Xcode project (do **not** commit this file — it's in `.gitignore`).

**c) Set the URL scheme in Info.plist**

In `Info.plist`, replace `YOUR_REVERSED_CLIENT_ID` with the reversed client ID from your OAuth credentials (e.g., `com.googleusercontent.apps.1234567890-abcxyz`).

### 4. Create an Xcode Project

The source files are organized as a Swift Package. To build a runnable iOS app:

1. In Xcode: **File → New → Project → App**
2. Name it **Momentum**, Bundle ID `com.yourname.momentum`
3. Add all files from `Sources/Momentum/` to the project
4. Under **Signing & Capabilities**:
   - Add **Push Notifications**
   - Add **Background Modes** → check *Background fetch* and *Background processing*
   - Add **EventKit** in the entitlements (calendar access is already in Info.plist)
5. Drag in `Momentum.entitlements` or recreate the capabilities in Xcode
6. In **Package Dependencies**, add:
   - `https://github.com/google/GoogleSignIn-iOS` (≥ 7.0)
   - `https://github.com/kishikawakatsumi/KeychainAccess` (≥ 4.2)

### 5. Register Background Tasks

In `AppDelegate.swift`, call:
```swift
BackgroundTaskHandler.registerAll()
BackgroundTaskHandler.scheduleCalendarSync()
BackgroundTaskHandler.scheduleCoachAnalysis()
```

Add these task identifiers to `Info.plist` under `BGTaskSchedulerPermittedIdentifiers`:
```
com.momentum.calendar-sync
com.momentum.coach-analysis
```

---

## Architecture

```
Sources/Momentum/
├── App/
│   ├── MomentumApp.swift          # @main entry, AppState
│   ├── AppDelegate.swift          # Push notifications, Google URL handling
│   └── BackgroundTaskHandler.swift# BGProcessingTask / BGAppRefreshTask
│
├── Models/
│   ├── Meeting.swift              # Meeting, Attendee, EventSource, Priority
│   ├── Task.swift                 # MomentumTask, TimeBlock, ReminderBenchmark
│   └── CoachInsight.swift         # CoachInsight, InsightType, WorkingHours
│
├── Services/
│   ├── CalendarService.swift      # EventKit: read/write native calendar
│   ├── GoogleAuthService.swift    # Google Sign-In, OAuth token management
│   ├── GmailService.swift         # Gmail REST API: email → meeting extraction
│   ├── GoogleCalendarService.swift# Google Calendar REST API
│   ├── NotificationService.swift  # UNUserNotificationCenter, all push logic
│   ├── NLPService.swift           # NSDataDetector + NaturalLanguage NER
│   ├── CoachService.swift         # Proactive insights, auto-scheduling engine
│   ├── PersistenceStore.swift     # JSON-backed local store (@Published)
│   └── SyncService.swift          # Orchestrates all sync sources
│
├── ViewModels/
│   ├── DashboardViewModel.swift
│   ├── MeetingsViewModel.swift
│   └── TasksViewModel.swift
│
└── Views/
    ├── MainTabView.swift
    ├── Onboarding/OnboardingView.swift
    ├── Dashboard/DashboardView.swift
    ├── Meetings/
    │   ├── MeetingsView.swift
    │   ├── MeetingDetailView.swift
    │   └── AddMeetingView.swift
    ├── Tasks/
    │   ├── TasksView.swift
    │   ├── TaskDetailView.swift
    │   └── AddTaskView.swift
    ├── Coach/CoachView.swift
    └── Settings/SettingsView.swift
```

---

## SMS / iMessage Note

iOS does not allow third-party apps to read SMS/iMessage content directly (this is restricted to Apple). As a workaround:

- **Share Extension**: Users can share a message text into Momentum via the iOS Share Sheet
- **Shortcuts Integration**: Build an Apple Shortcut that extracts text from Messages and passes it to Momentum via a custom URL scheme
- **Copy & Paste**: The Quick Add bar on the Tasks screen parses natural language — paste a message text and it extracts the date/time automatically

---

## Notification Benchmarks

Each meeting gets 4 layered push notifications by default:

| Trigger | Type | Sound |
|---|---|---|
| 1 day before | Normal banner | Default |
| 1 hour before | Normal banner | Default |
| 15 min before | Time-sensitive | Critical |
| 5 min before | Time-sensitive | Critical |

Each task with a deadline gets:

| Trigger | Notes |
|---|---|
| 1 week before deadline | Awareness |
| 2 days before deadline | Planning reminder |
| 1 day before deadline | Urgency |
| 3 hours before deadline | Final push |

All benchmarks are fully customizable per meeting/task.

---

## Coach Insights

The coach runs every 30 minutes (and on each sync) and surfaces:

- **Schedule Conflicts** — overlapping meetings
- **Overdue Tasks** — missed deadlines
- **Task Deadlines** — upcoming deadlines with insufficient scheduled time
- **Upcoming Meeting** — meetings starting within 2 hours
- **Preparation Reminders** — meetings in 24h with no agenda/notes
- **Focus Block Suggestions** — best available time slots for unfinished tasks
- **Daily Briefing** — morning summary of the day

---

## Privacy

- All data is stored locally on-device (JSON files in the app's Documents directory)
- Google access tokens are stored in the iOS Keychain
- No analytics or telemetry is collected
- Calendar data never leaves your device except when syncing with Google's own APIs under your account
