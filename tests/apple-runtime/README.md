# Apple Runtime Tests

These tests run the real application JavaScript against real WebKit IndexedDB. They use an isolated test library and a fixture cloud transport; they do not authenticate to Supabase or modify a real reading account. They verify runtime persistence and sync behavior, not live-cloud connectivity or physical-device UI behavior.

## macOS WebKit

From the repository root:

```sh
mkdir -p /tmp/mrt-runtime
python3 tests/apple-runtime/make_fixture.py /tmp/mrt-runtime/fixture.html
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swiftc tests/apple-runtime/Runtime.swift -o /tmp/mrt-runtime/runtime -framework WebKit -framework AppKit
/tmp/mrt-runtime/runtime /tmp/mrt-runtime/fixture.html file /tmp/mrt-runtime/phase1.json
/tmp/mrt-runtime/runtime /tmp/mrt-runtime/fixture.html file /tmp/mrt-runtime/phase2.json
/tmp/mrt-runtime/runtime /tmp/mrt-runtime/fixture.html file /tmp/mrt-runtime/phase3.json
```

Use an isolated test app/container when repeating the entire sequence. The three launches deliberately retain storage: the first saves offline edits, the second checks persistence and uploads to the fixture backend, and the third checks reload. A later launch repeats the reload check. The `html` loading mode reproduces the old directory-based reload failure; `file` uses the corrected native loading strategy.

## iOS WebKit

Run the generated fixture in a disposable copy of the Xcode project with a separate bundle identifier. Use the same persistent default `WKWebsiteDataStore` and bundled-file loading as the production wrapper. Adapt `Runtime` to `UIViewRepresentable`, retain it as the coordinator, and write results to the test app's Documents directory. Terminate and relaunch between phases. Do not replace the production app's library with fixture data.

## Safari

Start the isolated test server from the repository root:

```sh
python3 tests/apple-runtime/browser_server.py
```

Open `http://127.0.0.1:8765/` in Safari. The test-only toolbar connects a synthetic account, selects an offline launch, changes the simulated cloud title, inspects local storage, and opens the guest demo. Save the device copy through the app's actual Settings controls before selecting an offline launch.

To simulate an unreachable origin without changing the Mac's network settings:

```sh
curl -X POST http://127.0.0.1:8765/fixture-control/offline
curl -X POST http://127.0.0.1:8765/fixture-control/online
```

The offline control refuses the page and cloud responses; the service worker must provide the cached page. The control endpoints stay available solely to manage the fixture. Quit and reopen Safari between saving and checking persistence. Reconnect, preview sync, verify dates/conflicts, cancel once, then test both directions. A separate test account is needed to verify live Supabase writes.

## iPad Home Screen

Pending UI access: add the site to the Home Screen, save a device copy inside that installation, force-quit, reopen without a connection, and repeat the edit/persistence/sync checks. Verify that the shortcut's storage is separate from Safari and the native app. This cannot be established from the WKWebView tests alone.

## Physical Native App

Repeat the iOS runtime checks in the installed app, including the return-to-sign-in and reload actions. Simulator results do not establish physical-device storage behavior.
