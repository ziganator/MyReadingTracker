The tracked `ReadingTrackerWebView.swift` is the native WebKit wrapper used by the separate ReadingTrackerApp Xcode project. Keep it synchronized with that project's source when changing the wrapper. The bundled `reading_tracker.html` remains a copy of the repository's `index.html`.

The wrapper loads the bundled HTML with `loadFileURL`, rather than loading a string against the resource directory. This preserves the page on reload, including the offline-to-sign-in transition, while retaining the persistent default website data store.
