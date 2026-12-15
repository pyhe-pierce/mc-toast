# mc-toast

Pixel-exact **Minecraft Advancement HUD** for macOS — native Swift + AppKit, zero Electron, zero external dependencies.

Pop authentic, razor-sharp 2× pixel-art Minecraft achievements in the top-right corner of your Mac from any terminal command, AI coding agent, Git commit, or macOS system event.

<p align="center">
  <img src="assets/preview-normal.png" alt="Classic Gray Toast" />&nbsp;
  <img src="assets/preview-epic.png" alt="Enchanted Purple Toast" /><br/>
  <img src="assets/preview-success.png" alt="Emerald Success Toast" />&nbsp;
  <img src="assets/preview-gold.png" alt="Golden Loot Toast" /><br/>
  <img src="assets/preview-error.png" alt="Crimson Error Toast" />
</p>

## Highlights

* **Pixel-Exact Java Edition Rendering**: Hand-crafted `1x` pixel buffer scaled at exact `2x` integer nearest-neighbor (`interpolationQuality = .none`) — authentic notched corners, solid `2px` rim, zero blur, zero gradients, true Mojangles `5×7/5×8` proportional bitmap font with `color / 4` drop shadows.
* **Non-Activating Floating Overlay**: Stays visible across all macOS Spaces and full-screen apps without ever stealing focus. Smoothly slides in and **fades out after 6 seconds** by default (click the pixel `×` anytime to dismiss early, right-click for `Dismiss All`, or pass `--pin` to keep a toast pinned until manually closed).
* **36 Built-in 16×16 Sprites + Custom PNG**: 32 classic Minecraft 1.21.1 textures + 4 original pixel sprites (`coffee`, `cat`, `moon`, `laptop`), plus `--icon /path/to/any.png`.
* **Built-in 8-bit Chimes**: Synthesized in-memory PCM WAV chimes for `Task`, `Goal`, `Challenge`, and `Error` (mute with `--silent`).
* **AI Agent & Sandbox Friendly**: Runs a tiny invisible background daemon (`MCToast.app`, `LSUIElement = true`) with dual IPC (`/tmp/mc-toast.sock` + `/tmp/mc-toast-drop/`), so even sandboxed AI agents can trigger desktop notifications instantaneously.

## Quick Install (macOS 13+ / Apple Silicon & Intel)

Requires Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/pyhe-pierce/mc-toast.git
cd mc-toast
./install.sh                  # Builds MCToast.app, installs CLI & LaunchAgent
# Optional: also install the global git post-commit hook
./install.sh --with-git-hook
```

Ensure `~/.local/bin` is in your `$PATH`:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

Uninstall cleanly anytime:

```bash
./uninstall.sh
```

## CLI Usage

```bash
# Quick shorthand (fades out after 6s by default)
mc-toast "Build Passed" "0 errors, 0 warnings" --success -i diamond

# 5 semantic border styles
mc-toast "World Saved!" "Committed to main" --style normal -i writable_book
mc-toast "Overkill (Again)" "Shipped major refactor" --epic -i mace
mc-toast "Deploy Live!" "Production updated" --success -i emerald
mc-toast "Loot Acquired!" "Downloaded dataset" --gold -i gold_ingot
mc-toast "Build Failed" "3 TypeScript errors" --error -i barrier

# Custom duration or pin until manually clicked 'x'
mc-toast "Quick Note" "Fades out in 3 seconds" --ttl 3
mc-toast "Important!" "Stays until you click x" --epic --pin

# Custom hex title color, custom PNG icon, or silent mode
mc-toast "Custom" "Any #RRGGBB hex works" -c "#FFAA00" -i ~/icon.png --silent

# Wrap any long-running command (auto-reports success/failure + elapsed time)
mc-run npm run build
mc-run cargo test

# Utilities & watcher toggles
mc-toast --list-icons           # List all 36 built-in 16x16 icons
mc-toast --clear                # Dismiss all visible toasts
mc-toast --net-watch on|off     # Toggle network & VPN watcher
mc-toast --sys-watch on|off     # Toggle battery/audio/display/drive HUD
mc-toast --daily-watch on|off   # Toggle downloads/trash/wake watcher
mc-toast --browser-watch on|off # Toggle Chrome site rules
```

## Built-in Event Watchers (0% Idle Polling)

| Module | Triggers |
| :--- | :--- |
| **Network & VPN** | Wi-Fi / Ethernet drop (`NWPathMonitor`, 1.2s debounce), upstream internet dead (dual TCP probe `1.1.1.1:53` + `223.5.5.5:53`), reconnect (`Back Online!`), VPN tunnel toggle (`Entered The Nether` ↔ `Back to Overworld`). |
| **Hardware HUD** | Battery health via `IOKit` (`Low Health!` ≤20%, `Critical Health!` ≤10%, `Charging`, `Full HP Restored!` at 100%), Bluetooth/audio gear via `CoreAudio` (`Equipped!`), external displays (`New Dimension!`), removable USB drives (`Loot Found!`). |
| **Daily RPG** | `~/Downloads` completed (`Loot Acquired!` with extension-matched icon), `~/.Trash` emptied (`Into the Void!` with Lava Bucket — requires Full Disk Access for `MCToast.app`), sleep/wake (`Respawned!` after ≥3h sleep), midnight survival day counter (`New Day · Day XXX`). |
| **System Health & OS** | App crash reporter via `DiagnosticReports` (`Wasted! · <App> crashed`), thermal throttling (`Hot Stuff!` ↔ `Cooled Down!`), critical memory pressure (`Inventory Full!`), low disk space <15 GB (`No Room Left!`), macOS Dark/Light Mode switch (`Night Falls` ↔ `Dawn Breaks`). |
| **Chrome Site Rules** | Optional custom URL triggers via `~/.config/mc-toast/sites.json` (see `sites.example.json`, hot-reloaded on edit, 0% CPU when Chrome is not frontmost). |
| **Dev & Git** | Local dev server port auto-detect for `3000/5173/8000/8080/8787` (`Portal Opened!`), `mc-run <cmd>` build/deploy wrapper, and optional global `post-commit` Git hook (`World Saved!` & daily `Commit Spree!` at 5/10/20 commits). |

## Using with AI Coding Agents

Drop this one-liner into your agent instructions (`AGENTS.md` / `CLAUDE.md` / `GEMINI.md`):

```markdown
When completing a major milestone, build, or bug fix, trigger a desktop toast:
`mc-toast "<English Title>" "<Short description>" --epic -i nether_star`
```

## Disclaimer & License

Released under the [MIT License](LICENSE).

> **NOT AN OFFICIAL MINECRAFT PRODUCT. NOT APPROVED BY OR ASSOCIATED WITH MOJANG OR MICROSOFT.**
> Pixel item sprites are sourced from community-extracted Minecraft assets for personal fan/desktop utility use.
