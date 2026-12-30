<div align="center">

<img src="Sources/ReelApp/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" alt="YKReels App Icon" width="110" />

<h1>YKReels</h1>

<p><strong>Native iOS 17+ &amp; iPadOS vertical short-drama player — zero paywalls, zero coin economies, zero ads.</strong></p>

<p>
  <a href="#design-language">Design Language</a>
  &nbsp;&middot;&nbsp;
  <a href="#performance-budgets">Performance Budgets</a>
  &nbsp;&middot;&nbsp;
  <a href="#modular-architecture">Architecture</a>
  &nbsp;&middot;&nbsp;
  <a href="#daily-drama-catalog-pipeline">Catalog Pipeline</a>
  &nbsp;&middot;&nbsp;
  <a href="#building--sideloading">Build &amp; Sideload</a>
</p>

<table>
  <tr>
    <td><img src="covers/married-a-ceo-reclaimed-legacy.jpg" alt="Drama Cover" width="145" /></td>
    <td><img src="covers/the-dons-darling.jpg" alt="Drama Cover" width="145" /></td>
    <td><img src="covers/you-fired-a-tech-genius.jpg" alt="Drama Cover" width="145" /></td>
    <td><img src="covers/rejecting-phoenix-taming-dragon.jpg" alt="Drama Cover" width="145" /></td>
  </tr>
</table>

</div>

---

Short-form vertical drama apps are usually buried under coin timers, locked episode walls, and flashing overlays. **YKReels** (`com.ykreels.app`) strips all of that away into a pure **SwiftUI + AVFoundation** native experience engineered for 120Hz ProMotion displays and tight mobile memory budgets.

## Design Language

- **True Black OLED + Sakura Pink** — Pure `#000000` canvas accented with Soft Pastel Sakura Pink (`#FF8DA1`) and subtle atmospheric glow.
- **Apple Glassmorphism** — `.ultraThinMaterial` floating action rails, `0.5pt` specular borders, and frosted episode drawers.
- **Auto-Hiding Cinema HUD** — Only the essentials stay on screen (Title, compact `Ep 1 / 25` glass pill, scrubber); after 3 seconds of inactivity the HUD fades out completely so 9:16 video owns the entire viewport.
- **Spring Gesture Paging** — Vertical swipe transitions tuned to `Animation.spring(response: 0.32, dampingFraction: 0.82)` without per-frame dynamic blur thrashing.

## Performance Budgets

| Subsystem | Hard Constraint | Implementation |
| :--- | :--- | :--- |
| **Active `AVPlayer` Pool** | Max **3 players** (`Prev`, `Current`, `Next`) | `PlayerPoolCoordinator` pre-buffers adjacent episodes and immediately tears down off-window decoders |
| **Runtime Memory** | **`< 80 MB` RAM** | Immediate layer detachment and observation cleanup on swipe |
| **Offline Disk Cache** | **`250 MB` LRU ceiling** | `EpisodeDownloadManager` auto-evicts oldest unpinned chunks; one-tap cache flush in Library |
| **Persistence** | **SQLite WAL + FTS5** | Single external package (`GRDB.swift`) with throttled playback-progress writes |
| **Code Hygiene** | **`< 400` LOC / file** | Modular Swift Package Manager targets, `< 200` LOC coordinators, `< 35` LOC handlers |

## Modular Architecture

YKReels is organized into **7 Swift Package Manager modules** assembled into an iOS app via XcodeGen ([`project.yml`](project.yml)):

```mermaid
flowchart TD
  App["ReelApp<br/>@main YKReelsApp & Assets"] --> UI["ReelUI<br/>Feed · Explore · Library · Navigation"]
  UI --> Player["ReelPlayer<br/>3-Slot AVPlayer Pool"]
  UI --> Engine["ReelEngine<br/>Curated & Remote Catalog Sync"]
  UI --> Download["ReelDownload<br/>Background Downloads & 250MB LRU"]
  UI --> DB["ReelDatabase<br/>GRDB SQLite WAL + FTS5"]
  Engine --> DB
  Download --> DB
  Player --> Core["ReelCore<br/>Models · ReelTheme · Errors"]
  Engine --> Core
  Download --> Core
  DB --> Core
```

- **Flagship Pre-Seeded Miniseries:** Ships unlocked out of the box with all 25 episodes of *"Wrong Match, Right Crush"* (`WrongMatchRightCrushData.swift`), alongside curated vertical dramas and live remote catalog sync (`RemoteCatalogSyncService`).

## Daily Drama Catalog Pipeline

A zero-cost GitHub Actions workflow ([`.github/workflows/daily-drama-sync.yml`](.github/workflows/daily-drama-sync.yml)) runs [`scripts/drama_aggregator.py`](scripts/drama_aggregator.py) daily to verify streams and update [`catalog.json`](catalog.json), which the iOS app syncs directly on demand from the Library tab.

## Building & Sideloading

### Requirements
- macOS with **Xcode 16+** (Swift 5.10 / Swift 6)
- **iOS 17.0+** / **iPadOS 17.0+** target
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (to generate `YKReels.xcodeproj` from `project.yml`)

### Build & Test Locally

```bash
git clone https://github.com/kurtstanleydev/ykreels-ios.git
cd ykreels-ios

# Run Swift Package unit tests (Catalog, Repository, Download Manager, Player Pool, Sync)
swift test

# Generate the Xcode project and open in Xcode
xcodegen generate
open YKReels.xcodeproj
```

### CI & Sideloading

[`.github/workflows/build-and-test.yml`](.github/workflows/build-and-test.yml) compiles, runs `ReelTests`, and packages unsigned `.ipa` builds ready for **AltStore**, **SideStore**, **Sideloadly**, or **TrollStore** with zero developer hosting costs.
