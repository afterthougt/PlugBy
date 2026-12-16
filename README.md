<p align="center">
  <!-- TODO: add docs/icon.png -->
  <h1 align="center">PlugBy</h1>
  <p align="center"><b>Know when to plug in — before your MacBook hits 20%.</b></p>
  <p align="center">A tiny, free, open-source menu bar app for macOS.</p>
</p>

<!-- TODO: replace with a real screenshot / GIF of the hover tooltip -->
<!-- ![PlugBy tooltip](docs/screenshot.png) -->

```
20%  in 1h 42m  ·  3:20 PM
10%  in 2h 18m  ·  3:56 PM
 5%  in 2h 36m  ·  4:14 PM
```

Hover the plug icon in your menu bar. That's it.

## Why

macOS stopped showing battery time remaining in the menu bar back in 2016 (10.12.2).
The apps that bring it back mostly show one number: **time until 0%** — straight from macOS.

But nobody plans to run their laptop to 0%. You get low-battery warnings, the Mac goes to
sleep on you, and deep discharges wear Li-ion batteries faster than shallow ones.
What you actually want to know is:

> *"How long until I'm at 20%, and what time should I be near a charger?"*

PlugBy answers exactly that.

## Features

- **Time until 20 / 15 / 10 / 5 / 0 %** — pick up to 3 thresholds (default: 20, 10, 5)
- **Clock time** you'll reach each one (“≈ 3:20 PM”), not just a duration
- **Estimates from your actual usage**: reads the battery's real discharge current and
  averages it over roughly the last 15 minutes, so a burst of activity doesn't swing the number wildly
- **"If I unplug now"** estimate while on power (Apple Silicon; uses the system power telemetry)
- Hover for a compact view, click for details (drain rate in %/h and watts)
- **10 languages** — English (default), 한국어, 日本語, 简体中文, 繁體中文, Deutsch, Français, Español, Português (Brasil), Italiano. Switch anytime from the menu, or follow the system language.
- Launch at login, no Dock icon
- **No network access, no analytics, no tracking.** ~500 lines of Swift — read it yourself.

## Install

### Homebrew
```bash
brew install --cask --no-quarantine afterthougt/tap/plugby
```

> `--no-quarantine` avoids the macOS Gatekeeper warning since the release build isn't notarized yet.

### Download
Grab `PlugBy.zip` from [Releases](../../releases), unzip, move `PlugBy.app` to Applications.

> **First launch:** the release build isn't notarized yet, so macOS will block it.
> Open **System Settings → Privacy & Security**, scroll down, click **Open Anyway**.
> Or, in Terminal: `xattr -dr com.apple.quarantine /Applications/PlugBy.app`

### Build from source
Requires macOS 13+ and Xcode or the Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/afterthougt/PlugBy.git
cd PlugBy
./scripts/build.sh --install
```

Built from source, the app runs without any Gatekeeper prompt.

## How the estimate works

Every 20 seconds (and on every plug/unplug or % change) PlugBy reads:

| Source | What |
|---|---|
| `IOPSCopyPowerSourcesInfo` | the battery % you see in the menu bar, power source |
| `AppleSmartBattery` (IOKit) | discharge current `Amperage`, full-charge capacity `AppleRawMaxCapacity`, `Voltage` |
| `PowerTelemetryData.SystemLoad` | system power draw while on AC (Apple Silicon) |

It keeps a time-weighted exponential moving average of the current draw $I$ (τ = 15 min):

$$
\bar I \leftarrow \bar I + \left(1 - e^{-\Delta t/\tau}\right)(I - \bar I)
$$

and converts it to a drain rate and a time to each threshold $x$:

$$
r = \frac{\bar I}{C_{\text{full}}}\times 100\ \ [\%/\text{h}], \qquad
t_x = \frac{p - x}{r}\ \ [\text{h}]
$$

where $p$ is the current battery %. If the current can't be read, it falls back to scaling
macOS's own time-to-empty: $t_x = t_0 \cdot (p - x)/p$.

**Limitations.** It's an estimate. It assumes your next hour looks like your last ~15 minutes;
start a video export and it'll adapt within a few minutes. The first ~3 minutes after launch
or unplugging are marked *warming up*.

## Translations

All strings live in [`Sources/PlugBy/Strings.swift`](Sources/PlugBy/Strings.swift). Non-English translations were drafted without native review — if something reads off in your language, a one-line PR is hugely appreciated. New languages welcome too.

## Roadmap

- [ ] Optional notification when you're N minutes from a threshold
- [ ] Optional text in the menu bar (e.g. `1:42`) instead of icon only
- [ ] Developer ID signing + notarization, Homebrew cask
- [ ] App icon

PRs welcome.

## License

[MIT](LICENSE)
