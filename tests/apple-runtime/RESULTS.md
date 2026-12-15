# Apple Offline Storage And Sync Results — December 15, 2026

## Safari

Not completed. Safari UI access timed out, and Computer Use subsequently reported that permissions were not granted. No Safari persistence or sync result is claimed. macOS WKWebView testing below is separate from Safari application testing.

## iPad Home Screen

Not completed. Computer Use permissions prevented interacting with Safari and Add to Home Screen. Physical iPad testing and verification of the shortcut's separate storage remain pending.

## iOS WKWebView

Passed in an isolated iPad (A16) simulator app on iOS 26.3, using the production persistent website-data-store configuration and generated application fixture:

- Save book details and a reading session into real IndexedDB.
- Terminate the test app and relaunch; recover both changes and open the offline library.
- Preview sync and send changes through a fixture backend; retain safety copies and clear the dirty marker only after success.
- Terminate and relaunch again; retain the synced library and successfully reload the bundled page.
- Accept and cancel the in-app confirmation controls.

These are simulator runtime results with fixture cloud responses. Live Supabase sync and the installed physical app were not exercised.

## macOS WKWebView

Passed real IndexedDB commits, book/history editors, process termination/relaunch, offline hydration, sync preview/upload against the fixture transport, safety-copy retention, and in-app confirmation acceptance/cancellation.

Reproduced the old reload failure with `loadHTMLString` and a directory base URL. Switching to `loadFileURL` fixed the failure and retained IndexedDB storage. This correction was also verified in the iPad simulator.

## Fixes And Validation

- Load the bundled native page through its file URL so reload and offline-to-sign-in transitions work.
- Use app-rendered overwrite confirmations, avoiding dependence on native JavaScript confirm-panel support.
- Keep the native wrapper under version control and synchronize it with the separate Xcode project.
- JavaScript syntax validation, offline editing/sync regression checks, and the production iPhone 16e simulator build passed.
- Main, website, and Xcode HTML copies match. The website service worker matches the repository copy.

Cloud sync still uses multiple requests; an interruption may leave partial cloud changes. The existing safety copies, version checks, and unsynced device marker are retained. No other specific feature requests were outstanding in the handoff beyond the platform checks documented above.
