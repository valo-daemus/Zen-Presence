# Discord Developer Portal Application ID for "ZenithXI"
$DiscordAppId = "1576741538354962483"

# ==============================================================================
# 1. Auto-Detect Ashita Root Directory
# ==============================================================================
function Find-AshitaRoot {
    # Check 1: Currently running Ashita process
    $runningProc = Get-Process -Name "Ashita-cli", "Ashita" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $runningProc -and $runningProc.Path) {
        $procDir = Split-Path -Parent $runningProc.Path
        if (Test-Path (Join-Path $procDir "addons")) { return $procDir }
    }

    # Check 2: Windows Registry (App Paths / Uninstall keys)
    $regPaths = @(
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    foreach ($reg in $regPaths) {
        $entry = Get-ItemProperty $reg -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like "*Ashita*" -or $_.DisplayName -like "*ZenithXI*" } | Select-Object -First 1
        if ($null -ne $entry -and $entry.InstallLocation) {
            if (Test-Path (Join-Path $entry.InstallLocation "addons")) { return $entry.InstallLocation }
            $subAshita = Join-Path $entry.InstallLocation "Ashita"
            if (Test-Path (Join-Path $subAshita "addons")) { return $subAshita }
        }
    }

    # Check 3: Common standard & ZenithXI launcher install paths
    $commonPaths = @(
        "C:\Ashita",
        "C:\Ashita v4",
        "C:\Program Files\Ashita",
        "C:\Program Files (x86)\Ashita",
        "C:\Games\Ashita",
        "C:\Games\ZenithXI\Ashita",
        "$env:LOCALAPPDATA\ZenithXI\Ashita",
        "$env:USERPROFILE\Desktop\Ashita",
        "$env:USERPROFILE\Documents\Ashita"
    )

    foreach ($path in $commonPaths) {
        if (Test-Path (Join-Path $path "addons")) {
            return $path
        }
    }

    return $null
}

$AshitaRoot = Find-AshitaRoot

if ($null -eq $AshitaRoot) {
    Write-Warning "[-] Could not auto-detect the Ashita directory."
    $AshitaRoot = Read-Host "Enter the full path to your Ashita root folder (e.g., C:\Ashita)"
    if (-not (Test-Path (Join-Path $AshitaRoot "addons"))) {
        Write-Error "Invalid Ashita directory: '$AshitaRoot' does not contain an 'addons' folder. Aborting."
        exit 1
    }
}

Write-Host "[+] Detected Ashita root: $AshitaRoot" -ForegroundColor Cyan

$AddonsDir = Join-Path $AshitaRoot "addons"
$SourceDir = Join-Path $AddonsDir "Phxpresence"
$TargetDir = Join-Path $AddonsDir "ZenPresence"

# ==============================================================================
# 2. Create ZenPresence Directory
# ==============================================================================
if (-not (Test-Path -Path $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
    Write-Host "[+] Created directory: $TargetDir" -ForegroundColor Green
} else {
    Write-Host "[*] Directory already exists: $TargetDir" -ForegroundColor Yellow
}

# ==============================================================================
# 3. Write ZenPresence.lua (Author: Valo, Version: 1.1.1)
# ==============================================================================
$LuaContent = @'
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

$LuaPath = Join-Path $TargetDir "ZenPresence.lua"
$Utf8NoBom = New-Object System.Text.UTF8Encoding $False
[System.IO.File]::WriteAllText($LuaPath, $LuaContent, $Utf8NoBom)
Write-Host "[+] Wrote ZenPresence.lua (v1.1.1, App ID: $DiscordAppId) to: $LuaPath" -ForegroundColor Green

# ==============================================================================
# 4. Copy discord-rpc.dll from Phxpresence (or Fallback)
# ==============================================================================
$SourceDll = Join-Path $SourceDir "discord-rpc.dll"
$TargetDll = Join-Path $TargetDir "discord-rpc.dll"

if (Test-Path -Path $SourceDll) {
    Copy-Item -Path $SourceDll -Destination $TargetDll -Force
    Write-Host "[+] Copied discord-rpc.dll from Phxpresence." -ForegroundColor Green
} else {
    $FallbackDll = Get-ChildItem -Path $AshitaRoot -Filter "discord-rpc.dll" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $FallbackDll) {
        Copy-Item -Path $FallbackDll.FullName -Destination $TargetDll -Force
        Write-Host "[+] Copied discord-rpc.dll from fallback: $($FallbackDll.FullName)" -ForegroundColor Yellow
    } else {
        Write-Warning "[-] Could not locate discord-rpc.dll. Copy it manually into '$TargetDir'."
    }
}

# ==============================================================================
# 5. Append '/addon load zenpresence' to Default.txt
# ==============================================================================
$ScriptsDir = Join-Path $AshitaRoot "scripts"
$DefaultTxt = Join-Path $ScriptsDir "Default.txt"
$LoadCmd = "/addon load zenpresence"

if (-not (Test-Path -Path $ScriptsDir)) {
    New-Item -ItemType Directory -Path $ScriptsDir -Force | Out-Null
}

if (Test-Path -Path $DefaultTxt) {
    $currentScript = Get-Content -Path $DefaultTxt -Raw
    if ($currentScript -match "(?im)^\s*/addon\s+load\s+zenpresence\s*$") {
        Write-Host "[*] '$LoadCmd' is already present in Default.txt." -ForegroundColor Yellow
    } else {
        # Ensure clean newline before appending
        $prefix = if ($currentScript.Length -gt 0 -and -not $currentScript.EndsWith("`n")) { "`r`n" } else { "" }
        [System.IO.File]::AppendAllText($DefaultTxt, "$prefix$LoadCmd`r`n", $Utf8NoBom)
        Write-Host "[+] Appended '$LoadCmd' to: $DefaultTxt" -ForegroundColor Green
    }
} else {
    [System.IO.File]::WriteAllText($DefaultTxt, "$LoadCmd`r`n", $Utf8NoBom)
    Write-Host "[+] Created Default.txt with '$LoadCmd' at: $DefaultTxt" -ForegroundColor Green
}

Write-Host "`nDeployment complete. Discord App ID configured: $DiscordAppId" -ForegroundColor Cyan
