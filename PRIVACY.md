# Privacy Policy — ZenPresence (v1.1.1)

**Effective Date:** November 29, 2026  
**Application:** ZenPresence (`1576741538354962483` — ZenithXI)  
**Maintainer:** Valo

## 1\. Local-Only Operation

ZenPresence is a client-side Lua addon and installer utility that displays your active ZenithXI game session on your local Discord desktop profile through Discord Rich Presence (`discord-rpc.dll`). It runs strictly on your local Windows machine and does not operate external backend servers, databases, analytics endpoints, or telemetry collectors.

## 2\. Information Read Locally

While active in your game client, ZenPresence reads non-sensitive session state in local memory solely to format your Discord Rich Presence status:

- **Character Name:** Your active in-game character name.  
- **Job & Level:** Your current main job, sub-job, and levels (used for status text and selecting the matching job icon key).  
- **Current Zone:** Your active in-game zone name (when zone display is enabled).  
- **Session Start Time:** Local system timestamp recorded when the addon initializes to display elapsed session time.

## 3\. How Data Is Transmitted & Controlled

- Presence fields are sent directly from your game client to your local Discord desktop client over local Inter-Process Communication (IPC) via `discord-rpc.dll`.  
- No character data, account credentials, IP addresses, chat logs, or gameplay telemetry are transmitted to, collected by, or stored on servers operated by the maintainer.  
- You can toggle or stop presence updates at any time in-game with `/zp zone`, `/zp job`, or `/zp off`.

## 4\. Third-Party Services (Discord)

Once presence data is passed to Discord's desktop client, its display and processing are governed by Discord's Privacy Policy (`https://discord.com/privacy`) and Terms of Service (`https://discord.com/terms`).

## 5\. Data Retention & Age Eligibility

- The maintainer retains zero external user data. Unloading the addon or closing the game clears the presence status.  
- Users must meet Discord's minimum age requirements (13 years or older, or the applicable age in your region).

## 6\. Contact & Updates

For support or questions regarding ZenPresence, contact **Valo** via the ZenithXI community channels. Material changes to this policy will be noted by updating the Effective Date.