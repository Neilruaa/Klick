# Klick

A lightweight, native macOS menu bar metronome built with Swift, SwiftUI, and sample-accurate `AVAudioEngine` scheduling.

Klick lives solely in your menu bar (no Dock icon), synthesizes all click sounds programmatically with zero external audio assets, and stops audio hardware I/O completely when paused.

---

## Features

- **Sample-Accurate, Zero-Drift Timing:** Schedules synthesized `AVAudioPCMBuffer` clicks ahead of time on `AVAudioPlayerNode` using hardware-locked `AVAudioTime` (no `Timer` or `DispatchSourceTimer`).
- **3 Synthesized Sound Presets:**
  - **Woodblock** — warm, short percussive click
  - **Mechanical** — crisp analog tick/tock
  - **Digital** — clean sine/triangle pitch blip
- **Flexible Tempo Control (30–300 BPM):** Slider, `-`/`+` increment buttons (`⌥`+Click for `±5` BPM), click-to-type numeric entry, and a rolling 4-tap **Tap Tempo** button.
- **Time Signatures:** Quick presets (`2/4`, `3/4`, `4/4`, `5/4`, `6/8`, `7/8`, `9/8`, `12/8`) plus custom numerator (`1–16`) and denominator (`2`, `4`, `8`, `16`) selectors.
- **Interactive Beat Visualizer:** Real-time beat indicators synced with audio playback. Click any beat to cycle its state: **Accented → Normal → Muted**.
- **Subdivisions:** Switch between **Quarter** (`1/4`), **Eighth** (`1/8`), **Triplet** (`1/8₃`), and **Sixteenth** (`1/16`) notes with softer off-beats.
- **Menu Bar Quick Controls:** Right-click or `⌥`+Click the menu bar icon to start/stop immediately without opening the popover, with an optional live BPM readout while playing.
- **Native macOS Integration:** Tactile `280px` popover with system material vibrancy, full Light & Dark Mode support, master volume + mute toggle, `Launch at Login` (`SMAppService`), and persistent settings via `@AppStorage`.

---

## Requirements

- **macOS 13.0 (Ventura)** or later
- **Swift 5.9+** / **Xcode** (or Xcode Command Line Tools) to build from source

---

## Installation Tutorial

### 1. Clone the repository

```bash
git clone https://github.com/Neilruaa/Klick.git
cd Klick
```

### 2. Build the `.app` bundle

Run the included build script to compile a release binary, generate `Info.plist` (`LSUIElement = true`), and ad-hoc sign `build/Klick.app`:

```bash
./build_app.sh
```

### 3. Install into `/Applications` and launch

```bash
cp -R build/Klick.app /Applications/
open /Applications/Klick.app
```

Klick will appear as a metronome icon in your macOS menu bar with no Dock icon.

> **Note on Gatekeeper:** Because local builds are ad-hoc signed, if you move or download a `.app` build and macOS blocks opening it, Control-click `Klick.app` in Finder and choose **Open**, or clear the quarantine attribute if needed:
>
> ```bash
> xattr -dr com.apple.quarantine /Applications/Klick.app
> ```

> **Note on Launch at Login:** macOS `SMAppService` requires running Klick from the `.app` bundle (e.g., `/Applications/Klick.app`) rather than `swift run`.

---

## Usage & Shortcuts

| Action | Behavior |
| --- | --- |
| **Left-click** menu bar icon | Open or close the metronome popover |
| **Right-click** or **`⌥`+Click** menu bar icon | Toggle Play / Stop immediately |
| **`Space`** (popover focused) | Toggle Play / Stop |
| **Click BPM number** | Type an exact BPM (`30–300`) and press `Return` |
| **`⌥`+Click** `-` / `+` buttons | Step tempo by `±5` BPM |
| **Click a beat indicator** | Cycle beat state: **Accented → Normal → Muted** |
| **`⌘Q`** (popover focused) | Quit Klick |

---

## Development & Testing

Run directly from source during development:

```bash
swift run
```

Run the unit test suite (`KlickCoreTests` covering BPM-to-sample math, zero-drift checks, subdivision timing, Tap Tempo averaging, and waveform synthesis):

```bash
swift test
```

For architectural details and the sample-accurate scheduling math, see [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md).
