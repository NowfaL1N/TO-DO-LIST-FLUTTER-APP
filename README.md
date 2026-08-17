# Now-To-Do 📝✨

A modern, intuitive, and beautifully styled daily task management & productivity mobile application built with Flutter. **Now-To-Do** combines a soft **Pastel Neumorphism / Claymorphism** design language with local SQLite database persistence, interactive calendar views, weekly review analytics, and local notification scheduling.

---

## 🛠️ Tech Stack

- **Framework**: [Flutter](https://flutter.dev/) (Dart 3.x)
- **UI Design System**: Custom Vanilla Flutter Widgets implementing Pastel Neumorphism, Soft UI, Claymorphism, soft drop shadows, and subtle micro-animations.
- **Database & Persistence**: [SQLite (`sqflite`)](https://pub.dev/packages/sqflite) with in-memory fallback for Web & unit testing.
- **Notification Engine**: [`flutter_local_notifications`](https://pub.dev/packages/flutter_local_notifications) with [`timezone`](https://pub.dev/packages/timezone) for exact time task alarm reminders and daily morning/evening summaries.
- **Calendar Engine**: [`table_calendar`](https://pub.dev/packages/table_calendar) with custom pastel date markers and day selection.
- **Media & Avatar Support**: [`image_picker`](https://pub.dev/packages/image_picker) for profile picture selection.
- **Key Packages**: `intl` (date formatting), `shared_preferences`, `path_provider`, `path`.

---

## 🌟 Available Features & Options

### 1. Dashboard
- **Personalized Greeting**: Dynamic greeting ("Good morning / afternoon / evening") displaying the user's saved profile name and custom avatar.
- **Daily Progress Tracker**: Real-time progress bar computing today's completion percentage (`X / Y tasks completed`).
- **Quick Add Bar**: Fast, inline task creation directly from the dashboard.
- **Smart Rollover**: Dedicated card displaying Yesterday's Pending Tasks with quick "Move to Today" action.
- **Older Pending Tasks**: Access and complete overdue tasks from earlier dates.

### 2. Task Management & Filtering
- **Task Fields**: Title, description, date, time reminder, priority badge, and completion status.
- **Priority System**: 3 distinct priority badges:
  - `IMP` (Important - Pastel Pink/Red)
  - `NOT-IMP` (Not Important - Pastel Purple)
  - `NEED-TO-COMPLETE` (Need To Complete - Pastel Mint Green)
- **Filters & Search**: Filter tasks by `All`, `Pending`, or `Completed` tabs, plus instant full-text search across titles and descriptions.
- **Categorized Views**: Tasks organized into Overdue, Today, Upcoming, and Completed sections.

### 3. Single & Multi-Select Task Deletion
- **Single Task Delete**: Delete tasks directly from the task edit screen with a custom Neumorphic Confirmation Dialog.
- **Multi-Select Mode**: Long-press any task or tap the `Select` button to enter selection mode.
- **Filter-Aware Select All**: "Select All" selects only tasks visible in the current filter context (e.g. pending only).
- **Bulk Delete**: Safely delete multiple selected tasks simultaneously with notification cleanup and database verification.

### 4. Interactive Calendar
- **Full Month View**: Seamless month navigation with custom pastel dot indicators beneath dates containing tasks.
- **Day Task Inspection**: Select any calendar date to view or add tasks for that specific day.
- **Today Quick Jump**: One-tap button to snap back to the current date.

### 5. Task History & Weekly Review
- **Flexible Views**: Toggle between Date View, All Tasks View, and Weekly Review analytics.
- **Weekly Analytics**: Displays weekly completion rates, total completed tasks, and a daily bar breakdown chart.

### 6. Notifications & Daily Summaries
- **Task Reminders**: Local scheduled alarm notifications triggered at exact task times.
- **Morning Summary**: Daily reminder summarizing pending tasks for the day (configurable start time).
- **End-of-Day Summary**: Evening summary evaluating completed and rollover tasks (configurable end time).

### 7. Profile & Settings
- Customizable **Profile Name** and **Profile Picture**.
- Configurable **Day Start Time** (default: 06:00 AM) and **Day End Time** (default: 10:00 PM).
- **Older Pending Task Visibility** toggle.

### 8. Real-Time State Synchronization
- **Single Source of Truth**: All task operations write to SQLite first and broadcast updates via a central `ValueNotifier`.
- **Instant UI Refresh**: Completing or deleting a task on one screen immediately updates all open tab screens (Dashboard, Tasks, Calendar, History) without app restarts.

---

## 🚫 Features Not Available (App Boundaries)

To keep the application lightweight, privacy-focused, and fast, the following features are **not included**:

- ❌ **Cloud Sync / User Accounts**: 100% offline, privacy-first local storage. No cloud backend, firebase, or multi-device account sync.
- ❌ **Team Collaboration & Sharing**: Designed for personal productivity. No multi-user task sharing, comments, or team assignments.
- ❌ **Sub-Tasks / Nested Task Trees**: Tasks are single-level items (no multi-nested sub-task hierarchies).
- ❌ **Location-Based Reminders**: Reminders are strictly time-based local alarms (no GPS geofencing triggers).
- ❌ **File Attachments**: No attachment of PDF documents, images, or files to individual task notes.
- ❌ **Voice Assistant Creation**: Tasks are created via typing or Quick Add (no audio/voice task recording).

---

## 🚀 Getting Started & Building

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (v3.19.0 or higher)
- Android Studio / Android SDK (for Android build)

### Run Locally
```bash
# Clone the repository
git clone https://github.com/your-username/now-to-do.git

# Navigate into the project folder
cd now-to-do

# Install dependencies
flutter pub get

# Run on connected device or emulator
flutter run
```

### Run Tests & Static Analysis
```bash
# Static analysis
flutter analyze

# Run unit & widget tests
flutter test
```

### Build Optimized Release APK
The project is optimized for performance and minimal size (under 20 MB):

```bash
# Build release APK split per ABI (arm64-v8a, armeabi-v7a, x86_64)
flutter build apk --release --split-per-abi
```

Output APK location:
`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (~18.4 MB)
