# ZenPresence v1.1.1 — Setup & Deployment Guide

**Author:** Valo  
**Discord Application ID:** `1576741538354962483` (`ZenithXI`)  
**Supported Clients & Cores:** Ashita v4, Windower 4, ZenithCore, VanaCore

## 1\. Building `ZenPresence-Setup.exe` with `csc.exe` (No IExpress)

1. Place `discord-rpc.dll` (32-bit native Discord RPC binary) in the same folder as `Build-ZenPresenceExe.ps1`.  
2. Open PowerShell and run:

```
.\Build-ZenPresenceExe.ps1
```

3. Optionally specify a custom output folder:

```
.\Build-ZenPresenceExe.ps1 -OutputFolder "C:\Temp\ZenPresenceOut"
```

4. The script embeds `ZenPresence.lua` and `discord-rpc.dll` as managed resources using .NET `csc.exe`, compiles `ZenPresence-Setup.exe`, and signs the executable.

## 2\. Installing with `ZenPresence-Setup.exe`

1. Run `ZenPresence-Setup.exe`.  
2. Select your target Add-On folder (or `addons` directory) when prompted.  
   - If you select a folder already named `ZenPresence`, files install directly into that directory.  
   - Otherwise, files install into `<SelectedPath>\ZenPresence`.  
3. Launch your client and load `zenpresence`.

## 3\. Discord Developer Portal Art Assets

- Upload `zenithxi_logo` for the main presence emblem (`largeImageKey`).  
- Upload lowercase 3-letter job icons (`war`, `mnk`, `whm`, `blm`, `rdm`, `thf`, `pld`, `drk`, `bst`, `brd`, `rng`, `sam`, `nin`, `drg`, `smn`, `blu`, `cor`, `pup`, `dnc`, `sch`, `geo`, `run`) for dynamic job badges (`smallImageKey`).

## 4\. In-Game Commands (`/zp` or `/zenpresence`)

- `/zp on` — Enable Rich Presence updates  
- `/zp off` — Disable and clear Rich Presence  
- `/zp zone` — Toggle current zone display  
- `/zp job` — Toggle job and level display  
- `/zp update` — Force an immediate presence refresh