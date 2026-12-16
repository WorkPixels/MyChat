# MyChat

Lightweight, modular World of Warcraft addon (`Interface: 16001`) that enhances the default Blizzard chat frames without replacing them. Zero external dependencies.

## Features

- **Formatting & Player Levels**
  - Configurable timestamps (`24h`, `24h + Sec`, `12h`, `12h + Sec`, custom color; automatically pauses if Blizzard timestamps are active).
  - Class-colored player names across all standard chat channels.
  - Shortened channel & whisper tags (`[G]`, `[O]`, `[P]`, `[R]`, `[1]`, `[W]`, `[BN]`).
  - Passive player level caching (`[60:Name]`) from you, party/raid, guild, friends, `/who`, target, and mouseover.
- **Auto-Populated & Per-Tab Customizable Tabs**
  - Automatically creates and syncs **G** (Guild & Officer), **P** (Party & Raid), and **W** (Whispers) tabs without duplicates.
  - Create (`+ New Tab`) or delete custom chat tabs directly from the addon.
  - Per-tab formatting overrides (Timestamps, Format, Short Channels, Player Levels, Font Size) and per-tab channel subscriptions.
- **Navigation & Edit Box**
  - Mousewheel scrolling (`Shift` = top/bottom, `Ctrl` = fast scroll).
  - Floating Scroll-to-Bottom button when scrolled up.
  - Sticky channels and arrow keys in the edit box without holding `Alt`.
- **Links & Copy**
  - Clickable URLs (`http(s)://...`, `www....`) that open a pre-selected copy box.
  - Per-frame `Copy` button that opens a scrollable plain-text copy window.
- **Appearance & Layout**
  - Hide clutter buttons, unclamp chat frames to screen edges, move the edit box to the top, and customize font size & outline.
- **Chat History**
  - Saves and restores recent chat lines per frame across `/reload` and relogs.
- **Profiles**
  - `Default` profile plus per-character profiles, cloning, copying, and deleting.

## Slash Commands

- `/mychat` or `/mc` — Toggle the configuration window
- `/mychat help` — List commands
- `/mychat status` — Print current formatting status
- `/mychat tabs` — Sync `G`, `P`, and `W` tabs
- `/mychat addtab <name>` — Create a new chat tab
- `/mychat profile [name]` — Show or switch active profile
- `/mychat timestamps` | `classcolors` | `shortchannels` | `levels` — Toggle formatting options
- `/mychat clearhistory` — Clear saved per-character chat history
- `/mychat reset` — Reset the active profile to defaults

## Releasing to CurseForge

1. Add `## X-Curse-Project-ID: <your-id>` to `MyChat.toc`.
2. Add your CurseForge API token as a GitHub repository secret named `CF_API_KEY`.
3. Tag a release (`git tag v0.1.0; git push origin v0.1.0`) to trigger `.github/workflows/release.yml`.
