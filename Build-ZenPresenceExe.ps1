<#
.SYNOPSIS
    Builds and signs ZenPresence-Setup.exe (Self-Extracting Installer for ZenithXI).
.DESCRIPTION
    Packages ZenPresence.lua (v1.1.1) and discord-rpc.dll into a single, Authenticode-signed
    Windows executable (ZenPresence-Setup.exe) using Windows built-in IExpress.exe
    and a self-signed or commercial code-signing certificate.
#>

param(
    [string]$DiscordAppId = "1576741538354962483",
    [string]$CertThumbprint = ""
)

$ErrorActionPreference = "Stop"

# Launcher-friendly short description (25 characters)
$ShortDesc = "ZenithXI Discord Presence"
$WorkRoot = "C:\Temp\ZenPresenceBuild"
$PayloadDir = Join-Path $WorkRoot "payload"
$StagedExe = Join-Path $WorkRoot "ZenPresence-Setup.exe"
$OutputExe = Join-Path $PSScriptRoot "ZenPresence-Setup.exe"
$Utf8NoBom = New-Object System.Text.UTF8Encoding $False

# 1. Verify discord-rpc.dll is present alongside this build script
$SourceDll = Join-Path $PSScriptRoot "discord-rpc.dll"
if (-not (Test-Path -LiteralPath $SourceDll)) {
    Write-Error "Missing 'discord-rpc.dll' in '$PSScriptRoot'. Place the 32-bit discord-rpc.dll in '$PSScriptRoot' first."
    exit 1
}

$iexpressExe = Join-Path $env:SystemRoot "System32\iexpress.exe"
if (-not (Test-Path -LiteralPath $iexpressExe)) {
    Write-Error "Could not find iexpress.exe at '$iexpressExe'."
    exit 1
}

# Remove any stale/locked output EXE before building
if (Test-Path -LiteralPath $OutputExe) {
    Remove-Item -LiteralPath $OutputExe -Force -ErrorAction Stop
}

# 2. Prepare clean build staging directories in C:\Temp to avoid path-length / space issues in IExpress
if (Test-Path -LiteralPath $WorkRoot) {
    Remove-Item -LiteralPath $WorkRoot -Recurse -Force -ErrorAction Stop
}
New-Item -ItemType Directory -Path $PayloadDir -Force | Out-Null

# 3. Write ZenPresence.lua (v1.1.1) with Discord App ID 1576741538354962483
$LuaTemplate = @'
--[[
 * ZenPresence - Cross-Client Discord Rich Presence Addon for ZenithXI
 * Author: Valo
 * Version: 1.1.1
 * Supported Clients / Cores: Ashita v4, Windower 4, ZenithCore, VanaCore
--]]

-- ============================================================================
-- 1. Client / Core Environment Detection
-- ============================================================================
local is_ashita = (_G.AshitaCore ~= nil and _G.ashita ~= nil and _G.addon ~= nil);
local is_windower = (_G.windower ~= nil and not is_ashita);

-- Metadata declaration (Ashita & Windower compatible)
if (is_ashita) then
    addon.name = 'ZenPresence';
    addon.author = 'Valo';
    addon.version = '1.1.1';
    addon.desc = 'ZenithXI Discord Presence';
    addon.link = 'https://zenithxi.com/';
elseif (is_windower) then
    _addon.name = 'ZenPresence';
    _addon.author = 'Valo';
    _addon.version = '1.1.1';
    _addon.desc = 'ZenithXI Discord Presence';
    _addon.commands = { 'zenpresence', 'zp' };
end

-- ============================================================================
-- 2. Shared Libraries & FFI Discord RPC Bindings
-- ============================================================================
local ffi = require('ffi');
local res_windower = is_windower and require('resources') or nil;
if (is_ashita) then
    require('common');
end
local chat = is_ashita and require('chat') or nil;

pcall(function ()
    ffi.cdef[[
        typedef struct DiscordRichPresence {
            const char* state;
            const char* details;
            int64_t startTimestamp;
            int64_t endTimestamp;
            const char* largeImageKey;
            const char* largeImageText;
            const char* smallImageKey;
            const char* smallImageText;
            const char* partyId;
            int partySize;
            int partyMax;
            const char* matchSecret;
            const char* joinSecret;
            const char* spectateSecret;
            int8_t instance;
        } DiscordRichPresence;

        typedef struct DiscordEventHandlers {
            void (*ready)(const void* request);
            void (*disconnected)(int errorCode, const char* message);
            void (*errored)(int errorCode, const char* message);
            void (*joinGame)(const char* joinSecret);
            void (*spectateGame)(const char* spectateSecret);
            void (*joinRequest)(const void* request);
        } DiscordEventHandlers;

        void Discord_Initialize(const char* applicationId, DiscordEventHandlers* handlers, int autoRegister, const char* optionalSteamId);
        void Discord_Shutdown(void);
        void Discord_RunCallbacks(void);
        void Discord_UpdatePresence(const DiscordRichPresence* presence);
        void Discord_ClearPresence(void);
    ]];
end);

-- ============================================================================
-- 3. Configuration & State
-- ============================================================================
-- Discord Developer Portal Application ID named "ZenithXI"
local discord_app_id = '1576741538354962483';
local update_interval = 5.0; -- Seconds between presence refreshes

local zenpresence = {
    dll = nil,
    start_time = os.time(),
    last_check = 0,
    enabled = true,
    show_zone = true,
    show_job = true,
};

-- FFXI Job ID to 3-Letter Key Lookup (matches lowercase Art Asset keys: war.png .. run.png)
local jobs = {
    [1] = 'WAR', [2] = 'MNK', [3] = 'WHM', [4] = 'BLM',
    [5] = 'RDM', [6] = 'THF', [7] = 'PLD', [8] = 'DRK',
    [9] = 'BST', [10] = 'BRD', [11] = 'RNG', [12] = 'SAM',
    [13] = 'NIN', [14] = 'DRG', [15] = 'SMN', [16] = 'BLU',
    [17] = 'COR', [18] = 'PUP', [19] = 'DNC', [20] = 'SCH',
    [21] = 'GEO', [22] = 'RUN',
};

-- ============================================================================
-- 4. Cross-Core Abstraction Helpers (Ashita / Windower / ZenithCore / VanaCore)
-- ============================================================================
local function log_msg(msg, is_error)
    if (is_ashita) then
        if (is_error) then
            print(chat.header('ZenPresence'):append(chat.error(msg)));
        else
            print(chat.header('ZenPresence'):append(chat.message(msg)));
        end
    elseif (is_windower) then
        local color = is_error and 167 or 207;
        windower.add_to_chat(color, string.format('[ZenPresence] %s', msg));
    else
        print(string.format('[ZenPresence] %s', msg));
    end
end

local function file_exists(path)
    if (is_ashita and ashita.fs and ashita.fs.exists) then
        return ashita.fs.exists(path);
    elseif (is_windower and windower.file_exists) then
        return windower.file_exists(path);
    end
    local f = io.open(path, 'rb');
    if (f ~= nil) then
        f:close();
        return true;
    end
    return false;
end

local function load_discord_dll()
    local search_paths = {};

    if (is_ashita) then
        -- Supports standard Ashita v4, ZenithCore, and VanaCore directory layouts
        local install_path = AshitaCore:GetInstallPath();
        table.insert(search_paths, string.format('%s\\addons\\ZenPresence\\discord-rpc.dll', install_path));
        table.insert(search_paths, string.format('%s\\addons\\zenpresence\\discord-rpc.dll', install_path));
        table.insert(search_paths, string.format('%s\\addons\\Phxpresence\\discord-rpc.dll', install_path));
        table.insert(search_paths, string.format('%s\\discord-rpc.dll', install_path));
    elseif (is_windower) then
        -- Supports Windower 4, ZenithCore, and VanaCore addon paths
        local addon_path = windower.addon_path or (windower.windower_path .. 'addons\\ZenPresence\\');
        table.insert(search_paths, addon_path .. 'discord-rpc.dll');
        table.insert(search_paths, windower.windower_path .. 'addons\\ZenPresence\\discord-rpc.dll');
        table.insert(search_paths, windower.windower_path .. 'addons\\libs\\discord-rpc.dll');
        table.insert(search_paths, windower.windower_path .. 'discord-rpc.dll');
    end

    table.insert(search_paths, 'discord-rpc.dll');

    for _, path in ipairs(search_paths) do
        if (path == 'discord-rpc.dll' or file_exists(path)) then
            local ok, lib = pcall(ffi.load, path);
            if (ok and lib ~= nil) then
                return lib;
            end
        end
    end

    return nil;
end

local function get_player_snapshot()
    -- Ashita v4 / ZenithCore (Ashita) / VanaCore (Ashita)
    if (is_ashita) then
        local mm = AshitaCore:GetMemoryManager();
        local party = mm and mm:GetParty() or nil;
        local player = mm and mm:GetPlayer() or nil;
        local res = AshitaCore:GetResourceManager();

        if (party == nil or player == nil) then
            return { logged_in = false };
        end

        local name = party:GetMemberName(0);
        if (name == nil or name == '') then
            return { logged_in = false };
        end

        local zone_id = party:GetMemberZone(0);
        local zone_name = (res ~= nil and zone_id ~= nil) and res:GetString('zones.names', zone_id) or '';

        return {
            logged_in = true,
            name = name,
            mjob = player:GetMainJob(),
            mjob_lvl = player:GetMainJobLevel(),
            sjob = player:GetSubJob(),
            sjob_lvl = player:GetSubJobLevel(),
            zone = zone_name or '',
        };
    end

    -- Windower 4 / ZenithCore (Windower) / VanaCore (Windower)
    if (is_windower) then
        local player = windower.ffxi.get_player();
        local info = windower.ffxi.get_info();

        if (player == nil or not info or not info.logged_in or player.name == nil or player.name == '') then
            return { logged_in = false };
        end

        local zone_name = '';
        if (info.zone and res_windower and res_windower.zones and res_windower.zones[info.zone]) then
            zone_name = res_windower.zones[info.zone].en or '';
        end

        return {
            logged_in = true,
            name = player.name,
            mjob = player.main_job_id or 0,
            mjob_lvl = player.main_job_level or 0,
            sjob = player.sub_job_id or 0,
            sjob_lvl = player.sub_job_level or 0,
            zone = zone_name,
        };
    end

    return { logged_in = false };
end

-- ============================================================================
-- 5. Presence Builder & Updater
-- ============================================================================
local function update_presence()
    if (zenpresence.dll == nil or not zenpresence.enabled) then
        return;
    end

    local snap = get_player_snapshot();

    if (not snap.logged_in) then
        local presence = ffi.new('DiscordRichPresence');
        presence.details = 'ZenithXI - Character Select';
        presence.state = 'Idle';
        presence.startTimestamp = zenpresence.start_time;
        presence.largeImageKey = 'zenithxi_logo';
        presence.largeImageText = 'ZenithXI';
        zenpresence.dll.Discord_UpdatePresence(presence);
        return;
    end

    local m_code = jobs[snap.mjob] or '';
    local m_lvl = snap.mjob_lvl or 0;
    local s_code = jobs[snap.sjob] or '';
    local s_lvl = snap.sjob_lvl or 0;

    -- Build Job String for Details Line
    local job_str = '';
    if (zenpresence.show_job and m_code ~= '') then
        if (s_code ~= '' and s_lvl > 0) then
            job_str = string.format(' (%s%d/%s%d)', m_code, m_lvl, s_code, s_lvl);
        else
            job_str = string.format(' (%s%d)', m_code, m_lvl);
        end
    end

    -- Build Zone String for State Line
    local state_str = 'Playing on ZenithXI';
    if (zenpresence.show_zone and snap.zone ~= nil and snap.zone ~= '') then
        state_str = string.format('Zone: %s', snap.zone);
    end

    local details_str = string.format('%s%s', snap.name, job_str);

    -- Build Hover Text for Small Job Medallion
    local small_text = (m_code ~= '' and m_lvl > 0)
        and string.format('%s Lv.%d', m_code, m_lvl)
        or 'ZenithXI';

    local presence = ffi.new('DiscordRichPresence');
    presence.details = details_str;
    presence.state = state_str;
    presence.startTimestamp = zenpresence.start_time;
    presence.largeImageKey = 'zenithxi_logo';
    presence.largeImageText = 'ZenithXI';
    presence.smallImageKey = string.lower(m_code);
    presence.smallImageText = small_text;

    zenpresence.dll.Discord_UpdatePresence(presence);
end

-- ============================================================================
-- 6. Shared Command Handler (/zenpresence or /zp)
-- ============================================================================
local function handle_command(args)
    if (#args == 0) then
        log_msg('Commands: /zp [on | off | zone | job | update]');
        return;
    end

    local cmd = args[1]:lower();
    if (cmd == 'on') then
        zenpresence.enabled = true;
        update_presence();
        log_msg('Rich Presence enabled.');
    elseif (cmd == 'off') then
        zenpresence.enabled = false;
        if (zenpresence.dll ~= nil) then
            zenpresence.dll.Discord_ClearPresence();
        end
        log_msg('Rich Presence disabled.');
    elseif (cmd == 'zone') then
        zenpresence.show_zone = not zenpresence.show_zone;
        update_presence();
        log_msg('Show Zone: ' .. tostring(zenpresence.show_zone));
    elseif (cmd == 'job') then
        zenpresence.show_job = not zenpresence.show_job;
        update_presence();
        log_msg('Show Job: ' .. tostring(zenpresence.show_job));
    elseif (cmd == 'update') then
        update_presence();
        log_msg('Presence refreshed.');
    else
        log_msg('Commands: /zp [on | off | zone | job | update]');
    end
end

-- ============================================================================
-- 7. Lifecycle & Event Bindings (Ashita v4 & Windower 4)
-- ============================================================================
local function on_load()
    local lib = load_discord_dll();
    if (lib == nil) then
        log_msg('Failed to load discord-rpc.dll. Ensure 32-bit discord-rpc.dll is in the ZenPresence folder.', true);
        return;
    end

    zenpresence.dll = lib;

    local handlers = ffi.new('DiscordEventHandlers');
    zenpresence.dll.Discord_Initialize(discord_app_id, handlers, 1, nil);
    update_presence();

    log_msg('v1.1.1 loaded. Discord descriptor set to ZenithXI.');
end

local function on_unload()
    if (zenpresence.dll ~= nil) then
        zenpresence.dll.Discord_ClearPresence();
        zenpresence.dll.Discord_Shutdown();
    end
end

local function on_tick()
    if (zenpresence.dll == nil) then
        return;
    end

    zenpresence.dll.Discord_RunCallbacks();

    local now = os.clock();
    if ((now - zenpresence.last_check) >= update_interval) then
        zenpresence.last_check = now;
        update_presence();
    end
end

if (is_ashita) then
    ashita.events.register('load', 'zenpresence_load_cb', on_load);
    ashita.events.register('unload', 'zenpresence_unload_cb', on_unload);
    ashita.events.register('d3d_present', 'zenpresence_present_cb', on_tick);
    ashita.events.register('command', 'zenpresence_command_cb', function (e)
        local args = e.command:args();
        if (#args == 0 or (args[1]:lower() ~= '/zenpresence' and args[1]:lower() ~= '/zp')) then
            return;
        end
        e.blocked = true;
        table.remove(args, 1);
        handle_command(args);
    end);
elseif (is_windower) then
    windower.register_event('load', on_load);
    windower.register_event('unload', 'logout', on_unload);
    windower.register_event('prerender', on_tick);
    windower.register_event('zone change', 'job change', function ()
        zenpresence.last_check = 0;
        update_presence();
    end);
    windower.register_event('addon command', function (...)
        handle_command(Ellipsis);
    end);
end
'@
$LuaContent = $LuaTemplate -replace "local discord_app_id = '[^']+';", "local discord_app_id = '$DiscordAppId';"

[System.IO.File]::WriteAllText((Join-Path $PayloadDir "ZenPresence.lua"), $LuaContent, $Utf8NoBom)
Copy-Item -LiteralPath $SourceDll -Destination (Join-Path $PayloadDir "discord-rpc.dll") -Force

# 4. Write the internal installer payload script (runs inside the EXE)
$InnerInstallScript = @'
Add-Type -AssemblyName System.Windows.Forms

function Find-ZenithAshita {
    $regPaths = @(
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    foreach ($reg in $regPaths) {
        $entry = Get-ItemProperty $reg -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like "*ZenithXI*" -or $_.DisplayName -like "*Ashita*" } | Select-Object -First 1
        if ($null -ne $entry -and $entry.InstallLocation) {
            if (Test-Path (Join-Path $entry.InstallLocation "addons")) { return $entry.InstallLocation }
            $sub = Join-Path $entry.InstallLocation "Ashita"
            if (Test-Path (Join-Path $sub "addons")) { return $sub }
        }
    }

    $candidates = @(
        "$env:LOCALAPPDATA\ZenithXI\Ashita",
        "$env:LOCALAPPDATA\Programs\ZenithXI\Ashita",
        "C:\Games\ZenithXI\Ashita",
        "C:\ZenithXI\Ashita",
        "C:\Ashita",
        "C:\Ashita v4",
        "C:\Program Files\ZenithXI\Ashita",
        "C:\Program Files (x86)\ZenithXI\Ashita"
    )
    foreach ($p in $candidates) {
        if (Test-Path (Join-Path $p "addons")) { return $p }
    }
    return $null
}

$AshitaRoot = Find-ZenithAshita

if ($null -eq $AshitaRoot) {
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = "Select your ZenithXI Ashita folder (containing the 'addons' folder)"
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $AshitaRoot = $dialog.SelectedPath
    } else {
        exit 0
    }
}

$AddonsDir = Join-Path $AshitaRoot "addons"
if (-not (Test-Path $AddonsDir)) {
    [System.Windows.Forms.MessageBox]::Show("Selected folder does not contain an 'addons' directory:`n$AshitaRoot", "ZenPresence Installer", "OK", "Error")
    exit 1
}

$TargetDir = Join-Path $AddonsDir "ZenPresence"
New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null

Copy-Item -LiteralPath (Join-Path $PSScriptRoot "ZenPresence.lua") -Destination (Join-Path $TargetDir "ZenPresence.lua") -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot "discord-rpc.dll") -Destination (Join-Path $TargetDir "discord-rpc.dll") -Force

$ScriptsDir = Join-Path $AshitaRoot "scripts"
if (-not (Test-Path $ScriptsDir)) { New-Item -ItemType Directory -Path $ScriptsDir -Force | Out-Null }

$ScriptFiles = @("Default.txt")
Get-ChildItem -Path $ScriptsDir -Filter "*.txt" -ErrorAction SilentlyContinue | ForEach-Object {
    if ($ScriptFiles -notcontains $_.Name) { $ScriptFiles += $_.Name }
}

$Utf8NoBom = New-Object System.Text.UTF8Encoding $False
foreach ($file in $ScriptFiles) {
    $fullPath = Join-Path $ScriptsDir $file
    if (Test-Path $fullPath) {
        $raw = Get-Content -Path $fullPath -Raw
        if ($raw -match "(?im)/addon\s+load\s+phxpresence") {
            $raw = $raw -replace "(?im)^(\s*/addon\s+load\s+phxpresence.*)$", "# `$1"
            [System.IO.File]::WriteAllText($fullPath, $raw, $Utf8NoBom)
        }
        if ($raw -notmatch "(?im)^\s*/addon\s+load\s+zenpresence\s*$") {
            $prefix = if ($raw.Length -gt 0 -and -not $raw.EndsWith("`n")) { "`r`n" } else { "" }
            [System.IO.File]::AppendAllText($fullPath, "$prefix/addon load zenpresence`r`n", $Utf8NoBom)
        }
    } elseif ($file -eq "Default.txt") {
        [System.IO.File]::WriteAllText($fullPath, "/addon load zenpresence`r`n", $Utf8NoBom)
    }
}

[System.Windows.Forms.MessageBox]::Show(
    "ZenPresence v1.1.1 (ZenithXI Discord Presence) has been installed to:`n$TargetDir`n`nRestart ZenithXI or type '/addon load zenpresence' in-game.",
    "ZenPresence Installed",
    "OK",
    "Information"
)
'@

[System.IO.File]::WriteAllText((Join-Path $PayloadDir "install.ps1"), $InnerInstallScript, $Utf8NoBom)

# 5. Generate IExpress Directive (.SED) with quoted TargetName and clean short paths
$SedPath = Join-Path $WorkRoot "ZenPresence.sed"
$SedContent = @"
[Version]
Class=IEXPRESS
SEDVersion=3
[Options]
PackagePurpose=InstallApp
ShowInstallProgramWindow=1
HideExtractAnimation=1
UseLongFileName=1
InsideCompressed=0
CAB_FixedSize=0
CAB_ResvCodeSigning=0
RebootMode=N
InstallPrompt=
DisplayLicense=
FinishMessage=
TargetName="$StagedExe"
FriendlyName=$ShortDesc
AppLaunched=powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File install.ps1
PostInstallCmd=<None>
AdminQuietInstCmd=
UserQuietInstCmd=
SourceFiles=SourceFiles
[Strings]
FILE0="ZenPresence.lua"
FILE1="discord-rpc.dll"
FILE2="install.ps1"
[SourceFiles]
SourceFiles0=$PayloadDir
[SourceFiles0]
%FILE0%=
%FILE1%=
%FILE2%=
"@

[System.IO.File]::WriteAllText($SedPath, $SedContent, [System.Text.Encoding]::ASCII)

Write-Host "[*] Compiling ZenPresence-Setup.exe via IExpress..." -ForegroundColor Cyan
$iexpress = Start-Process -FilePath $iexpressExe -ArgumentList "/N `"$SedPath`"" -Wait -PassThru

if ($iexpress.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $StagedExe)) {
    Write-Host "[-] IExpress exited with code $($iexpress.ExitCode). Staging directory preserved at: $WorkRoot" -ForegroundColor Red
    Write-Host "[-] Try running manually to view IExpress dialogs: iexpress.exe /N `"$SedPath`"" -ForegroundColor Yellow
    Write-Error "IExpress compilation failed with exit code $($iexpress.ExitCode)."
    exit 1
}

Copy-Item -LiteralPath $StagedExe -Destination $OutputExe -Force
Write-Host "[+] Built executable: $OutputExe" -ForegroundColor Green

# 6. Digitally Sign the Executable (Authenticode)
$Cert = $null
if ($CertThumbprint -ne "") {
    $Cert = Get-ChildItem -Path "Cert:\CurrentUser\My\$CertThumbprint" -ErrorAction SilentlyContinue
}

if ($null -eq $Cert) {
    $Cert = Get-ChildItem -Path "Cert:\CurrentUser\My" -CodeSigningCert | Where-Object { $_.Subject -like "*Valo*" } | Select-Object -First 1
}

if ($null -eq $Cert) {
    Write-Host "[*] Creating self-signed Code Signing Certificate for 'Valo'..." -ForegroundColor Yellow
    $Cert = New-SelfSignedCertificate `
        -Subject "CN=Valo, O=ZenithXI Community" `
        -Type CodeSigningCert `
        -KeyUsage DigitalSignature `
        -CertStoreLocation "Cert:\CurrentUser\My" `
        -NotAfter (Get-Date).AddYears(5)

    $CerPath = Join-Path $PSScriptRoot "Valo-CodeSigning.cer"
    Export-Certificate -Cert $Cert -FilePath $CerPath | Out-Null
    Write-Host "[+] Exported public certificate to: $CerPath" -ForegroundColor Green
}

$SigResult = Set-AuthenticodeSignature -FilePath $OutputExe -Certificate $Cert -HashAlgorithm SHA256 -TimestampServer "http://timestamp.digicert.com"
if ($SigResult.Status -eq "Valid" -or $SigResult.Status -eq "UnknownError") {
    Write-Host "[+] Signed ZenPresence-Setup.exe (Status: $($SigResult.Status), Thumbprint: $($Cert.Thumbprint))" -ForegroundColor Green
} else {
    Write-Warning "Signing returned status: $($SigResult.Status) - $($SigResult.StatusMessage)"
}

# Clean up staging folder
Remove-Item -LiteralPath $WorkRoot -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "`nDone! Ready for distribution: $OutputExe" -ForegroundColor Cyan
