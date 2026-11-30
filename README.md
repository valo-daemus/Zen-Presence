# ZenPresence (v1.1.1)

**Cross-Client Discord Rich Presence Addon for ZenithXI**  
**Author:** Valo  
**Supported Clients / Cores:** Ashita v4, Windower 4, ZenithCore, VanaCore  
**Discord Application ID:** `1576741538354962483`

---

## Features
- **Cross-Core Detection:** Automatically detects Ashita v4, Windower 4, ZenithCore, and VanaCore environments.
- **Dynamic Job Medallions:** Maps your active main job ID to its corresponding Discord Rich Presence small image asset (`war` through `run`) with `<JOB> Lv.<Level>` hover tooltips.
- **Live Status Details:** Displays character name, main/sub job & levels, current zone, and elapsed session time.
- **In-Game Toggles:** Customize visibility on the fly with `/zp` or `/zenpresence`.

---

## Repository Structure
```text
ZenPresence/
├── ZenPresence.lua                 # Main cross-client Rich Presence addon (v1.1.1)
├── Install-ZenPresence.ps1         # Automated PowerShell installer for Ashita/ZenithCore/VanaCore
├── Build-ZenPresenceExe.ps1        # IExpress + Authenticode builder for ZenPresence-Setup.exe
├── docs/
│   ├── index.html                  # Public Privacy Policy & Terms of Service page (for GitHub Pages)
│   └── DISCORD_SETUP.md            # Discord Developer Portal & 22 job icons setup guide
├── .gitignore
├── LICENSE
└── README.md
```

---

## Quick Installation

### Option 1: Automated Installer (Recommended for Ashita / ZenithCore / VanaCore)
1. Download the latest release (`ZenPresence-Setup.exe` or the release archive containing `ZenPresence.lua`, `Install-ZenPresence.ps1`, and 32-bit `discord-rpc.dll`) from the **[Releases](../../releases)** page.
2. Run **`ZenPresence-Setup.exe`** (or right-click **`Install-ZenPresence.ps1`** and select **Run with PowerShell**).
3. Launch ZenithXI — `ZenPresence` loads automatically via `scripts/Default.txt`.

### Option 2: Manual Installation
- **Ashita v4 / ZenithCore / VanaCore:**
  1. Create `<ClientRoot>\addons\ZenPresence\`.
  2. Place `ZenPresence.lua` and 32-bit `discord-rpc.dll` inside `<ClientRoot>\addons\ZenPresence\`.
  3. Add `/addon load zenpresence` to `<ClientRoot>\scripts\Default.txt` (or run `/addon load zenpresence` in-game).
- **Windower 4:**
  1. Create `<WindowerRoot>\addons\ZenPresence\`.
  2. Place `ZenPresence.lua` and 32-bit `discord-rpc.dll` inside `<WindowerRoot>\addons\ZenPresence\`.
  3. Add `lua load zenpresence` to `<WindowerRoot>\scripts\init.txt` (or run `//lua load zenpresence` in-game).

---

## In-Game Commands
Use `/zp` or `/zenpresence` (prefix with `//` in Windower):

| Command | Description |
| :--- | :--- |
| `/zp on` | Enable Discord Rich Presence updates |
| `/zp off` | Disable and clear Discord Rich Presence |
| `/zp zone` | Toggle current zone display in status |
| `/zp job` | Toggle main/sub job and level display in status |
| `/zp update` | Force an immediate presence refresh |

---

## Building `ZenPresence-Setup.exe` from Source
1. Place the 32-bit `discord-rpc.dll` binary (from `win32-dynamic`) in the repository root alongside `Build-ZenPresenceExe.ps1`.
2. Run in PowerShell:
   ```powershell
   .\Build-ZenPresenceExe.ps1
   ```
3. The script compiles `ZenPresence-Setup.exe` via Windows IExpress and signs it using a local or self-signed Authenticode code-signing certificate.

---

## Legal & Discord Compliance
- **Privacy Policy & Terms of Service:** Available in `docs/index.html` (and hosted via GitHub Pages when enabled).
- **License:** MIT License — see [LICENSE](LICENSE).
