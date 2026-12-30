<div align="center">

<img src="Sources/ReelApp/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" alt="YKReels App Icon" width="104" />

<h1>YKReels</h1>

<p><em>Zero coin timers. Zero locked Episode 8 cliffhangers. Zero banner ads.<br />Just 9:16 vertical micro-dramas on True Black OLED with Sakura Pink glass.</em></p>

<p>
  <a href="#the-3-slot-film-reel">Player Engine</a>
  &nbsp;&middot;&nbsp;
  <a href="#now-showing-out-of-the-box">Catalog</a>
  &nbsp;&middot;&nbsp;
  <a href="#7-target-swift-architecture">Architecture</a>
  &nbsp;&middot;&nbsp;
  <a href="#build--sideload">Build &amp; Sideload</a>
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

Every mainstream short-drama app turns a 90-second episode into a slot machine of coins, paywalls, and blinking popups. **YKReels** (`com.ykreels.app`) is a pure native **SwiftUI + AVFoundation** vertical drama player for **iOS 17+** and **iPadOS 17+** built around a single rule: strip away everything except the story.

### Palette & Cinema HUD
- `#000000` **True Black OLED** backdrop · `#FF8DA1` **Soft Pastel Sakura Pink** primary accent · `#FFB3C1` **Sakura Mist** highlights
- `.ultraThinMaterial` floating action rail with `0.5pt` specular edges and `Animation.spring(response: 0.32, dampingFraction: 0.82)` vertical swipe physics
- **3-Second Auto-Hide:** After 3 seconds of playback, the minimal HUD (`Title`, `Ep 1 / 25` glass pill, scrubber) dissolves completely so full-bleed 9:16 video owns the screen.

## The 3-Slot Film Reel

Instead of leaking video decoders as you binge-swipe through episodes, [`PlayerPoolCoordinator`](Sources/ReelPlayer/PlayerPoolCoordinator.swift) enforces a strict three-slot sliding window:

```text
  ┌─────────────────────┐     ┌─────────────────────────┐     ┌─────────────────────┐
  │  PREVIOUS EPISODE   │ ◄── │     CURRENT EPISODE     │ ──► │    NEXT EPISODE     │
  │  Warm Rewind Slot   │     │   Active 9:16 Playback  │     │  Pre-Buffered 5–10s │
  └─────────────────────┘     └─────────────────────────┘     └─────────────────────┘
        Swipe past window -> immediate pause, layer detach & decoder release
```

| Hard Budget | Ceiling | How It's Enforced |
| :--- | :--- | :--- |
| **Active `AVPlayer` Instances** | `<= 3` players | Strictly `Previous`, `Current`, `Next` |
| **Playback RAM** | `< 80 MB` | Immediate decoder & observer teardown on off-screen slots |
| **Offline Disk Cache** | `250 MB` LRU | `EpisodeDownloadManager` auto-evicts oldest unpinned chunks + 1-tap flush |
| **External Dependencies** | **1** (`GRDB.swift`) | SQLite WAL + FTS5 search; everything else is native Apple frameworks |
| **Code Discipline** | `< 400` LOC / file | `< 200` LOC coordinators, `< 35` LOC handlers |

## Now Showing Out of the Box

- **Pre-Seeded Flagship Miniseries:** All 25 episodes of *"Wrong Match, Right Crush"* ship unlocked immediately inside [`WrongMatchRightCrushData.swift`](Sources/ReelEngine/Curated/WrongMatchRightCrushData.swift) alongside curated vertical dramas.
- **Zero-Cost Daily Catalog Sync:** [`.github/workflows/daily-drama-sync.yml`](.github/workflows/daily-drama-sync.yml) runs [`scripts/drama_aggregator.py`](scripts/drama_aggregator.py) every day to verify streams and update [`catalog.json`](catalog.json) — synced directly by `RemoteCatalogSyncService` in the Library tab with zero server hosting costs.

## 7-Target Swift Architecture

```mermaid
flowchart TD
  App["ReelApp<br/>@main YKReelsApp & Assets"] --> UI["ReelUI<br/>PlayerFeed · Explore · Library"]
  UI --> Player["ReelPlayer<br/>3-Slot AVPlayer Pool"]
  UI --> Engine["ReelEngine<br/>Curated & Remote Catalog Sync"]
  UI --> Download["ReelDownload<br/>Background Tasks & 250MB LRU"]
  UI --> DB["ReelDatabase<br/>GRDB SQLite WAL + FTS5"]
  Engine & Download --> DB
  Player & Engine & Download & DB --> Core["ReelCore<br/>Models · ReelTheme · Errors"]
```

## Build & Sideload

Requires macOS, **Xcode 16+** (`iOS 17.0+`), and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
git clone https://github.com/kurtstanleydev/ykreels-ios.git
cd ykreels-ios

swift test           # Run Catalog, Repository, Download, Player Pool & Sync tests
xcodegen generate    # Generate YKReels.xcodeproj from project.yml
open YKReels.xcodeproj
```

[`.github/workflows/build-and-test.yml`](.github/workflows/build-and-test.yml) builds and tests automatically, outputting unsigned `.ipa` packages ready for **AltStore**, **SideStore**, **Sideloadly**, or **TrollStore**.
