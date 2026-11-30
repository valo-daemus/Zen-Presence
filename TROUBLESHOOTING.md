# ZenPresence v1.1.1 — Troubleshooting Guide

## `csc.exe` Not Found During Build

- Verify .NET Framework 4.x is installed under `C:\Windows\Microsoft.NET\Framework\v4.0.30319\csc.exe` or `C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe`.  
- Confirm `discord-rpc.dll` is present alongside `Build-ZenPresenceExe.ps1` before running the build script.

## Failed to Load `discord-rpc.dll`

- Confirm the 32-bit `discord-rpc.dll` binary is extracted inside your `ZenPresence` addon folder.  
- Check that your game client matches the 32-bit architecture expected by `discord-rpc.dll`.

## Discord Status Not Updating

- Verify the Discord desktop client is running and signed in.  
- Run `/zp update` (or `//zp update` in Windower) to force a refresh, or `/addon reload zenpresence` to reinitialize `Discord_Initialize`.  
- Allow 5–10 minutes after saving Art Assets in the Discord Developer Portal for CDN propagation.