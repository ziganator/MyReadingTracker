# Apple Offline Storage And Sync Results — December 15, 2026

## Safari

Passed in the Safari application after Computer Use access was enabled, using the isolated localhost fixture:

- Save a device snapshot through Settings.
- Open it offline and save book notes, a reading session, and a title change through the real UI.
- Quit Safari, make the fixture origin refuse page and cloud requests, reopen Safari, and load the cached page through its service worker.
- Recover the offline notes and reading session after the browser restart.
- Reconnect, change the fixture cloud title to create a conflict, inspect both timestamps and the conflict warning, cancel and reopen the preview, then confirm device-to-cloud upload.
- Change the fixture cloud again and confirm cloud-to-device replacement.
- Verify the sync button remains enabled after saving a device snapshot with the fix below.
- Visually verify that the guest demo opens on Library with book covers; all 50 demo entries have selected Open Library cover IDs.

Cloud requests in these UI checks used the localhost test backend, not the production Supabase account.

## iPad Home Screen

Still not completed. Permissions were enabled and the iPad (A16) simulator eventually displayed its Home Screen and Safari. The simulator initially had a black display; restart and CoreSimulator service recovery were attempted. Its input API then repeatedly failed with `AXError.cannotComplete`, and a direct simulator test-URL launch timed out. No Home Screen installation, persistence, or storage-isolation result is claimed. This is now a simulator responsiveness/input blocker rather than the earlier permission blocker. Physical iPad testing also remains pending.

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
- Re-enable the manual sync button after a device snapshot finishes saving.
- Preserve reading-session notes/dates when changing unrelated book metadata, and target the session represented by the editor when reading fields are changed.
- Preserve session notes when saving a reading status.
- Add covers for all 50 guest books and start the guest demo on the Library tab.
- JavaScript syntax validation, offline editing/sync regression checks, and the production iPhone 16e simulator build passed.
- Main, website, and Xcode HTML copies match. The website service worker matches the repository copy.

Cloud sync still uses multiple requests; an interruption may leave partial cloud changes. The existing safety copies, version checks, and unsynced device marker are retained. No other specific feature requests were outstanding in the handoff beyond the platform checks documented above.
