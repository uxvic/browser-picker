<div align="center">
  <img src="assets/icon.png" width="128" alt="Browser Picker icon">
  <h1>Browser Picker</h1>
  <p><b>Choose which browser opens every link — the macOS feature Apple never shipped.</b></p>
  <p>
    <img alt="Platform" src="https://img.shields.io/badge/macOS-13%2B-000?logo=apple">
    <img alt="Swift" src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?logo=swift">
    <img alt="License" src="https://img.shields.io/badge/license-MIT-3F52E3">
  </p>
  <img src="assets/hero.png" width="620" alt="The Browser Picker panel">
</div>

---

## The problem

If you run more than one browser — say one for work, one for personal — macOS gives you exactly **one** default. Every link from an app (Slack, Mail, a PDF) is forced into that browser, and the wrong-context ones cost you a copy‑paste‑switch tax dozens of times a day. iOS asks you which browser to use. macOS never did.

**Browser Picker** sits between your links and your browsers. Click a link anywhere, and it pops a fast, native chooser of your installed browsers — click, or press `1`–`9`, and it opens where it belongs.

## Features

- **Every link, your choice** — a menu‑bar agent registered as the default browser; every `http`/`https` link routes through a picker.
- **Routing rules** — send `*.slack.com` or `github.com` straight to a browser and skip the picker; a bare domain matches its subdomains but *not* lookalikes (`github.com.evil.com` never matches).
- **Learns your habits** — it notices which browser you pick per site and suggests a rule after a few times, and pre‑highlights your most‑used browser so `↩` is a one‑key open.
- **Jump to open tabs** — if the link is already open in that browser, it switches to the existing tab instead of duplicating it.
- **Private mode** — hold `⇧` (or toggle) to open in an incognito/private window.
- **Choose your layout** — Horizontal, Vertical, a **Curved** arc, or a frosted **Dial**.
- **Feels alive** — trackpad haptics, a spring entrance, drag the panel anywhere, and it stays put across Spaces until you choose.
- **Private by design** — no telemetry, no network calls. Nothing about your links leaves your Mac.

<div align="center"><img src="assets/curved.png" width="440" alt="The curved layout"></div>

## How it works

There's no API to inject a picker into the link‑opening flow. The trick: the app **registers itself as a web browser** and is set as your system default, so macOS routes every link to it. It reads the URL, shows the picker, and relaunches the *real* browser you choose. All public, App‑Store‑safe APIs — no SIP disabling, no private APIs, no accessibility permissions.

## Build & run

Requirements: macOS 13+, Xcode / the Swift toolchain.

```bash
git clone https://github.com/uxvic/browser-picker.git
cd browser-picker
./build.sh
open -a "Browser Picker"
```

`build.sh` compiles the sources into `~/Applications/Browser Picker.app`, generates the icon, ad‑hoc signs it, and registers it with Launch Services. Then open the menu‑bar icon and **Set as default browser**.

> **Note:** the build pins `-target arm64-apple-macos13.0`. Without it, the toolchain stamps a minimum‑OS newer than the running system and Launch Services refuses to run the app (`kLSIncompatibleSystemVersionErr / -10825`).

## Roadmap

- Sparkle auto‑updates + notarized DMG so it installs and updates for everyone
- Command‑palette layout (type to filter)
- Pause/snooze, lost‑default warning, global hotkey
- Rules: URL tester, drag‑reorder, per‑rule private mode
- Full VoiceOver / Reduce‑Motion pass

## The story

Browser Picker was built in public, dead‑ends and all — the crash that broke every link on the machine, the design explorations, the trade‑offs. Read [`CASE-STUDY.md`](CASE-STUDY.md).

## License

[MIT](LICENSE) © Victor Adedini
