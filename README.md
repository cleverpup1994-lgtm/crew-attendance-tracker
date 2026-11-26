# Crew Attendance Tracker

A simple Flutter app for Android that tracks who's on the job site and for how long. Tap a name to clock in or out. The app totals weekly hours, splits out overtime, estimates labor cost, and copies a clean timesheet for payroll.

**Try it:** download `crew-attendance.apk` from the [latest release](../../releases/latest) and install it on an Android phone. It works fully offline.

## Screenshots

<p>
<img src="docs/screenshots/attendance_on_site.png" width="250" alt="On site screen">
<img src="docs/screenshots/attendance_timesheet.png" width="250" alt="Weekly timesheet with overtime">
<img src="docs/screenshots/attendance_crew.png" width="250" alt="Crew list with pay rates">
</p>

Rendered by CI from the real app with a made-up demo crew (`tool/screenshots`).

## Why I built it

I've worked as a rigger and foreman and kept attendance for big crews by hand. The usual tools are a clipboard, a group text and a spreadsheet at the end of the week. This app puts that whole job in one phone screen a foreman can run with gloves on.

## Features

- **On site:** one big Clock in / Clock out button per worker, a live "in since 7:02 AM · 3h 15m" timer, and a "4 / 6 here" headcount
- **Clock in everyone** with one tap for the morning start
- **Unpaid breaks** recorded at clock-out (none, 15, 30, 45 or 60 min)
- **Weekly timesheet:** hours per worker, **overtime past 40 hours** at time and a half, total labor cost, and back/forward through past weeks
- **Fix mistakes:** edit any shift's clock-in, clock-out or break; a shift that ran past midnight is handled; a clock-out before clock-in is blocked
- **Export:** copies the week as CSV (shift rows plus a payroll summary) to paste into Google Sheets or Excel
- **Crew list** with role and optional hourly rate
- **Offline and private:** data stays on the phone and is saved after every tap, so nothing is lost if the app closes mid-shift

## How it's built

```
lib/
  main.dart                  Loads saved data, starts the app
  theme.dart                 Dark theme with safety orange
  logic/
    models.dart              Worker and Shift, with JSON for saving
    timesheet.dart           Pure weekly math: week boundaries, overtime, pay, CSV
    crew_store.dart          App state (ChangeNotifier) with auto-save
  screens/
    home_screen.dart         Bottom tabs
    onsite_screen.dart       Clock in/out
    crew_screen.dart         Add, edit and remove workers
    timesheet_screen.dart    Weekly totals and the shift editor
  widgets/common.dart        Shared UI pieces and formatting
test/                        Unit and widget tests
```

- **Logic is separate from UI.** All the hours and pay math lives in `timesheet.dart` with no Flutter imports, so it's fully unit-tested.
- **Storage is pluggable.** The app saves to the phone with `shared_preferences`. Tests use an in-memory store and a fake clock, so time-based behavior is tested exactly.
- **State management** uses Flutter's built-in `ChangeNotifier` + `ListenableBuilder`, with no extra frameworks.
- **CI:** every push runs `flutter analyze`, the tests and a release build, then publishes the APK (`.github/workflows/build.yml`).

**Rules worth knowing:** a week runs Monday to Sunday, and a shift counts toward the week it started in. Overtime uses the US federal 40-hour weekly rule. Some states (like California) also have daily overtime, which would be a small change to `timesheet.dart`.

## Run it yourself

```bash
flutter create --platforms=android .   # generates the android/ folder
flutter pub get
flutter test
flutter run
```

---

© 2026 Abel Rios / Habex Studios. All rights reserved. This code is shared so people can review my work. It's not licensed for reuse.
