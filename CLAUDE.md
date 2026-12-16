# PlugBy

macOS menu bar app (Swift + AppKit, no Xcode project). Hover the icon → time and clock time until the chosen battery thresholds (20/15/10/5/0 %).

## Build
- `./scripts/build.sh` → universal (arm64 + x86_64) `build/PlugBy.app` + `build/PlugBy.zip`, ad-hoc signed.
- `./scripts/build.sh --install` → also copies to `~/Applications` and relaunches.
- Both architectures must build with **zero warnings**. Min macOS 13: no 14+ APIs (e.g. `MainActor.assumeIsolated`) without `#available`.
- Compiled with `-parse-as-library`; the entry point is `@main enum PlugByMain` in `App.swift`. Don't add a `main.swift`.
- Claude Code sandbox: the x86_64 compile fails with "Operation not permitted" on the clang ModuleCache → run the build outside the sandbox.
- CI: `.github/workflows/build.yml` builds on push; a `v*` tag attaches `PlugBy.zip` to a GitHub Release.

## Files
- `Sources/PlugBy/App.swift` — battery reading (IOKit), drain-rate EMA, report text, menu, entry point.
- `Sources/PlugBy/Strings.swift` — all UI strings, 10 languages (English default).
- `Resources/Info.plist` — bundle ID `com.afterthougt.plugby`, `LSUIElement`.
- `scripts/build.sh`, `README.md`, `LICENSE` (MIT).

## Battery data (verified on M5 Pro, macOS 27)
- `AppleSmartBattery`: `Amperage` mA (negative = discharging), `Voltage` mV, `PowerTelemetryData.SystemLoad` mW.
- mAh capacity keys (`AppleRawMaxCapacity`, `FullChargeCapacity`, …) may exist only inside `BatteryData`; top-level `MaxCapacity` is 100 (%).
- ioreg values refresh roughly once a minute.

## Rules
- No external dependencies. No network access (no analytics, update checks, telemetry).
- Every new user-facing string goes into `Strings.swift` for **all 10 languages**.
- Keep it small and readable; the README promises "~500 lines of Swift".
