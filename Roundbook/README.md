# Roundbook

A two-screen Flutter visit log for field agents. Record a shop, an outcome and an optional note. Today's visits appear newest first. Each entry shows **Pending**, **Syncing** or **Synced**.

[Watch the 19-second offline sync demo](demo/roundbook.mp4) · Captured from Flutter widget tests with simulated connectivity and fictional data.

## Run

With Flutter 3.32.8 and Chrome installed, run this from the project root. Flutter fetches dependencies automatically.

```sh
flutter run -d chrome
```

For Android or iOS, start an emulator or connect a phone, then run `flutter run` and select the device. Android requires the Android SDK. iOS requires macOS, Xcode and CocoaPods. Initial setup needs internet. Once installed, the mobile app can start and record visits offline.

## Try a failure in under a minute

1. Open the three-dot menu and check **Simulate outage**.
2. Log “Maple Market”, choose **Follow up**, and enter “Owner returns Friday”. The entry stays pending.
3. Uncheck **Simulate outage**. Watch the same entry sync. The simulated outage resets when the process restarts.
4. For a restart test on a phone, enable airplane mode with Wi-Fi off, log another visit, then force-close and reopen. The entry should still be pending. Restore connectivity and watch it sync.

On web, use the same browser profile and origin for persistence. A fresh Chrome debug profile or a different port has separate storage. A hosted demo needs an initial online load. Clearing site data or uninstalling the app removes local records.

## How it works

- **Storage** — `lib/book.dart` writes one JSON record per visit to Hive (device files on mobile, IndexedDB in browsers). A visit starts unsynced. The form waits for the write before closing. A failed write keeps the draft on screen.
- **Queue** — Pending records are the queue. No separate list can get out of step. A single sync loop handles one visit at a time. A request arriving during a pass schedules another pass. A send has an eight-second timeout. Only a successful acknowledgement and local update mark a visit synced.
- **Retry** — `lib/main.dart` checks connectivity at launch, on resume, on connection changes and every 15 seconds while active. Saving and ending a simulated outage also trigger sync. A failed send stops the pass and leaves the record for retry. No background service runs after the app closes.
- **Dates** — UTC timestamps are grouped by the device's local calendar day. The log shows today only. The pending count and sync loop cover all days.
- **Local stub** — The demo endpoint waits 750 ms and stores received visits in memory by stable ID. It treats a network interface as available even if that network cannot reach the internet. The outage switch simulates unavailability. Synced means the stub acknowledged the visit. There is no remote backup. Use sample data.

## Checks

```sh
flutter analyze
flutter test
```

The tests use a temporary Hive database. They cover a failed send and restart, duplicate suppression during concurrent sync requests, a date boundary, and form validation.

## Optional GitHub Pages demo

Use a regular project repository named `roundbook`. In **Settings → Pages → Build and deployment**, select **GitHub Actions**. Push to `main` or manually run **Check and publish Roundbook** from Actions. The included workflow tests the app and builds it for the repository path. Copy the resulting deployment URL after the workflow succeeds.

## One improvement

Replace the stub with a durable API that accepts an idempotent PUT keyed by visit ID. If the server saves a visit and the phone loses signal before receiving the response, a retry can safely use the same ID.
