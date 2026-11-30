# Discord Developer Portal & Job Icons Setup (v1.1.1)

## 1. Discord Application Configuration
- **Application Name:** `ZenithXI` (displays as *"Playing ZenithXI"* on Discord profiles)
- **Pre-Configured Application ID:** `1576741538354962483` (already set in `ZenPresence.lua` v1.1.1)

If you want to point ZenPresence to your own custom Discord Developer Portal app, update `discord_app_id` in `ZenPresence.lua` or pass `-DiscordAppId "<YOUR_ID>"` to `Build-ZenPresenceExe.ps1`.

---

## 2. Rich Presence Art Assets (22 Job Icons)
In your Discord Developer Portal application under **Rich Presence → Art Assets**, upload the 22 job PNGs (`war.png` through `run.png`) using the exact lowercase asset names below:

| Asset Key | Job | Asset Key | Job |
| :--- | :--- | :--- | :--- |
| `war` | Warrior | `sam` | Samurai |
| `mnk` | Monk | `nin` | Ninja |
| `whm` | White Mage | `drg` | Dragoon |
| `blm` | Black Mage | `smn` | Summoner |
| `rdm` | Red Mage | `blu` | Blue Mage |
| `thf` | Thief | `cor` | Corsair |
| `pld` | Paladin | `pup` | Puppetmaster |
| `drk` | Dark Knight | `dnc` | Dancer |
| `bst` | Beastmaster | `sch` | Scholar |
| `brd` | Bard | `geo` | Geomancer |
| `rng` | Ranger | `run` | Rune Fencer |

*(Optional)* Upload your server emblem PNG and name the asset `zenithxi_logo` for the main large presence icon (`largeImageKey`).
