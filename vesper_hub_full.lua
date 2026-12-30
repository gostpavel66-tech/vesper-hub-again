--[[
  Vesper Hub (Madium / executor script)
  - Rayfield UI
  - ESP: teams (Crook, Arms Dealer, Heavy Arms Dealer, Car Dealer, Taxi driver, Luxury Car Dealer, Civilian, Bus Driver, Highway Maintenance)
         + full police team (Police, MI5, Guard, Paramedic, Military)
         + wanted/not-wanted filter for civilians
         + Names / Distance / Health
  - Special ESP: Cameras, Safes, MoneyPrinters
  - Silent aim (not aimbot/aimlock): aims at valid targets (wanted civilians / others per filter)
  - Hitbox expander: 1x-5x, Body/Head
  - Rage: Bhop, Anti-aim (spins character not camera), No recoil button
  - Gun mods: No spread, No recoil, Infinite ammo, Rapid fire (1-120 shots per shot)
  - Misc: Xray (0-1 transparency), Hit sound effects (Rust/Normal/Minecraft/TF2/Other/Retro/Custom), Discord invite button, Unload
  Notes:
  - Everything defaults OFF.
  - Generic hub: some games use custom gun/team systems; this uses hooks + live stat patching for best coverage.
]]

local function clonerefSafe(x)
    if cloneref then
        local ok, r = pcall(cloneref, x)
        if ok and r then return r end
    end
    return x
end

local Players = clonerefSafe(game:GetService("Players"))
local RunService = clonerefSafe(game:GetService("RunService"))
local UIS = clonerefSafe(game:GetService("UserInputService"))
local Teams = clonerefSafe(game:GetService("Teams"))
local Workspace = clonerefSafe(game:GetService("Workspace"))
local ReplicatedStorage = clonerefSafe(game:GetService("ReplicatedStorage"))
local Lighting = clonerefSafe(game:GetService("Lighting"))
local StarterGui = clonerefSafe(game:GetService("StarterGui"))
local HttpService = clonerefSafe(game:GetService("HttpService"))
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local getgenv = getgenv or function() return _G end
local env = getgenv()
env.VesperHub = env.VesperHub or {}
local HUB = env.VesperHub

-- unload previous instance if re-executed
if HUB.Unload then
    pcall(function() HUB.Unload() end)
end

--// State (ALL OFF by default)
local State = {
    UI = {
        Loaded = false,
    },
    ESP = {
        Enabled = false,
        Names = false,
        Distance = false,
        Health = false,
        MaxDistance = 2500,
        TeamToggles = {
            Crook = false,
            ["Arms Dealer"] = false,
            ["Heavy Arms Dealer"] = false,
            ["Car Dealer"] = false,
            ["Taxi Driver"] = false,
            ["Taxi driver"] = false,
            ["Luxury Car Dealer"] = false,
            Civilian = false,
            ["Bus Driver"] = false,
            ["Highway Maintenance"] = false,
            Police = false,
            MI5 = false,
            Guard = false,
            Paramedic = false,
            Military = false,
        },
        WantedOnlyForCivilians = false,
        ShowNotWantedCivilians = false,
        ShowWantedCivilians = false,
    },
    SpecialESP = {
        Cameras = false,
        Safes = false,
        MoneyPrinters = false,
        MaxDistance = 3000,
    },
    SilentAim = {
        Enabled = false,
        FOV = 180,
        MaxDistance = 1500,
        TargetPart = "Head",
        TargetWanted = false,
        TargetNotWanted = false,
        TargetPoliceTeams = false,
        RequireVisible = false,
    },
    Hitbox = {
        Enabled = false,
        SizeMultiplier = 2,
        ExpandBody = false,
        ExpandHead = false,
        Transparency = 0.7,
    },
    Rage = {
        Bhop = false,
        AntiAim = false,
        AntiAimSpeed = 12,
        AntiAimMode = "Spin", -- Spin / Jitter
        NoRecoil = false,
    },
    GunMods = {
        NoRecoil = false,
        NoSpread = false,
        InfiniteAmmo = false,
        RapidFire = false,
        RapidFireShots = 1,
    },
    Misc = {
        XrayEnabled = false,
        XrayTransparency = 0.5,
        HitSoundEnabled = false,
        HitSoundMode = "Rust Headshot",
        CustomHitSoundId = "",
    },
    Chams = {
        Enabled = false,
        BodyEnabled = false,
        WeaponEnabled = false,
        BodyMaterial = "ForceField", -- ForceField / Neon
        WeaponMaterial = "ForceField", -- ForceField / Neon
        BodyColor = Color3.fromRGB(255, 80, 80),
        WeaponColor = Color3.fromRGB(80, 180, 255),
        BodyTransparency = 0.2,
        WeaponTransparency = 0.1,
    }
}

HUB.State = State
HUB.Connections = HUB.Connections or {}
HUB.Drawings = HUB.Drawings or {}
HUB.SpecialDrawings = HUB.SpecialDrawings or {}
HUB.Originals = HUB.Originals or {}
HUB.HitboxCache = HUB.HitboxCache or {}
HUB.Desync = HUB.Desync or { Active = false, OriginalAutoRotate = nil }
HUB.OriginalPartProps = HUB.OriginalPartProps or {}
HUB.ChamObjects = HUB.ChamObjects or {}
HUB._unloaded = false

local function addConn(conn)
    if conn then table.insert(HUB.Connections, conn) end
    return conn
end

local function disconnectAll()
    for i, c in ipairs(HUB.Connections) do
        pcall(function() c:Disconnect() end)
        HUB.Connections[i] = nil
    end
    table.clear(HUB.Connections)
end

local function isExecutorCall()
    if not checkcaller then return false end
    local ok, v = pcall(checkcaller)
    return ok and v == true
end

local function isAlive(plr)
    local char = plr and plr.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    return hum and hrp and hum.Health > 0
end

local function getHumanoid(plr)
    local char = plr and plr.Character
    return char and char:FindFirstChildOfClass("Humanoid") or nil
end

local function getHRP(plr)
    local char = plr and plr.Character
    return char and char:FindFirstChild("HumanoidRootPart") or nil
end

local function getHead(plr)
    local char = plr and plr.Character
    if not char then return nil end
    return char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
end

local function safeGetAttr(inst, name)
    local ok, v = pcall(function()
        return inst:GetAttribute(name)
    end)
    if ok then return v end
    return nil
end

local function getTeamName(plr)
    if not plr then return "No Team" end

    -- 1) Standard Roblox Team property
    local okTeam, teamObj = pcall(function() return plr.Team end)
    if okTeam and teamObj then
        if typeof(teamObj) == "Instance" then
            local okName, n = pcall(function() return teamObj.Name end)
            if okName and typeof(n) == "string" and n ~= "" then
                return n
            end
        elseif typeof(teamObj) == "string" and teamObj ~= "" then
            return teamObj
        end
    end

    -- 2) Common attributes on Player
    local attrKeys = {"Team", "TeamName", "team", "teamName", "Role", "Job", "Occupation", "Department", "Faction", "Group", "Squad"}
    for _, attrName in ipairs(attrKeys) do
        local v = safeGetAttr(plr, attrName)
        if typeof(v) == "string" and v ~= "" then return v end
        if typeof(v) == "Instance" then
            local okN, n = pcall(function() return v.Name end)
            if okN and typeof(n) == "string" and n ~= "" then return n end
        end
    end

    -- 3) Generic attribute scan
    local okAttrs, attrs = pcall(function() return plr:GetAttributes() end)
    if okAttrs and typeof(attrs) == "table" then
        for attrName, v in pairs(attrs) do
            if typeof(v) == "string" and v ~= "" then
                local ln = string.lower(tostring(attrName))
                if ln == "team" or ln == "teamname" or ln == "job" or ln == "role"
                    or ln == "occupation" or ln == "department" or ln == "faction"
                    or ln:find("team", 1, true) or ln:find("job", 1, true) or ln:find("role", 1, true) then
                    return v
                end
            end
        end
    end

    -- 4) Direct child values on Player
    local childNames = {"Team", "TeamName", "Role", "Job", "Occupation", "Department", "Faction", "Group", "CurrentTeam"}
    for _, childName in ipairs(childNames) do
        local v = plr:FindFirstChild(childName)
        if v then
            if v:IsA("StringValue") and v.Value ~= "" then return v.Value end
            if v:IsA("ObjectValue") and v.Value then
                local okN, n = pcall(function() return v.Value.Name end)
                if okN and typeof(n) == "string" and n ~= "" then return n end
            end
            if v:IsA("Folder") then
                local nv = v:FindFirstChild("Name") or v:FindFirstChild("Value") or v:FindFirstChild("TeamName")
                if nv and nv:IsA("StringValue") and nv.Value ~= "" then return nv.Value end
            end
        end
    end

    -- 5) leaderstats / data containers
    for _, containerName in ipairs({"leaderstats", "stats", "PlayerData", "Data", "Values", "Status"}) do
        local container = plr:FindFirstChild(containerName)
        if container then
            for _, statName in ipairs({"Team", "TeamName", "Job", "Role", "Department", "Occupation", "Faction"}) do
                local s = container:FindFirstChild(statName)
                if s then
                    if s:IsA("StringValue") and s.Value ~= "" then return s.Value end
                    if s:IsA("ObjectValue") and s.Value then
                        local okN, n = pcall(function() return s.Value.Name end)
                        if okN and typeof(n) == "string" and n ~= "" then return n end
                    end
                end
            end
        end
    end

    -- 6) Character attributes
    local char = plr.Character
    if char then
        for _, attrName in ipairs({"Team", "TeamName", "Role", "Job", "Occupation", "Department", "Faction"}) do
            local v = safeGetAttr(char, attrName)
            if typeof(v) == "string" and v ~= "" then return v end
        end
    end

    -- 7) TeamColor -> Teams service lookup
    local okTc, teamColorValue = pcall(function() return plr.TeamColor end)
    if okTc and teamColorValue then
        for _, t in ipairs(Teams:GetTeams()) do
            if t:IsA("Team") then
                local okMatch, match = pcall(function() return t.TeamColor == teamColorValue end)
                if okMatch and match then
                    return t.Name
                end
            end
        end
    end

    return "No Team"
end

local POLICE_TEAMS = {
    Police = true,
    MI5 = true,
    Guard = true,
    Paramedic = true,
    Military = true,
}

local CIVILIAN_TEAM_NAMES = {
    Civilian = true,
    Civilians = true,
}

local function isPoliceTeam(teamName)
    if POLICE_TEAMS[teamName] then return true end
    local lowered = string.lower(tostring(teamName or ""))
    if lowered:find("police", 1, true) or lowered:find("mi5", 1, true) or lowered:find("guard", 1, true)
        or lowered:find("paramedic", 1, true) or lowered:find("military", 1, true) or lowered:find("sheriff", 1, true)
        or lowered:find("swat", 1, true) or lowered:find("fbi", 1, true) or lowered:find("law", 1, true) then
        return true
    end
    return false
end

local function isCivilianTeam(teamName)
    if CIVILIAN_TEAM_NAMES[teamName] then return true end
    local lowered = string.lower(tostring(teamName or ""))
    return lowered == "civilian" or lowered == "civilians" or lowered:find("civilian", 1, true)
end

local function isWanted(plr)
    if not plr then return false end
    for _, attr in ipairs({"Wanted", "IsWanted", "wanted", "isWanted"}) do
        local v = safeGetAttr(plr, attr)
        if v == true then return true end
        if type(v) == "number" and v > 0 then return true end
        if type(v) == "string" then
            local s = string.lower(v)
            if s == "true" or s == "wanted" or s == "yes" then return true end
            local n = tonumber(v)
            if n and n > 0 then return true end
        end
    end

    local wantedVal = plr:FindFirstChild("Wanted") or plr:FindFirstChild("IsWanted") or plr:FindFirstChild("wanted")
    if wantedVal then
        if wantedVal:IsA("BoolValue") and wantedVal.Value == true then return true end
        if (wantedVal:IsA("IntValue") or wantedVal:IsA("NumberValue")) and wantedVal.Value > 0 then return true end
        if wantedVal:IsA("StringValue") then
            local s = string.lower(wantedVal.Value)
            if s == "true" or s == "wanted" or s == "yes" then return true end
            local n = tonumber(wantedVal.Value)
            if n and n > 0 then return true end
        end
    end

    for _, containerName in ipairs({"leaderstats", "stats", "Data", "PlayerData", "Values"}) do
        local container = plr:FindFirstChild(containerName)
        if container then
            local w = container:FindFirstChild("Wanted") or container:FindFirstChild("Bounty") or container:FindFirstChild("wanted")
            if w then
                if w:IsA("BoolValue") then return w.Value end
                if w:IsA("IntValue") or w:IsA("NumberValue") then return w.Value > 0 end
                if w:IsA("StringValue") then
                    local n = tonumber(w.Value)
                    if n and n > 0 then return true end
                    local s = string.lower(w.Value)
                    if s == "true" or s == "yes" or s == "wanted" then return true end
                end
            end
        end
    end

    local char = plr.Character
    if char then
        local v = safeGetAttr(char, "Wanted")
        if v == true then return true end
        local cw = char:FindFirstChild("Wanted")
        if cw and cw:IsA("BoolValue") and cw.Value then return true end
    end

    local teamName = getTeamName(plr)
    local lowered = string.lower(tostring(teamName or ""))
    if lowered:find("wanted", 1, true) or lowered:find("criminal", 1, true) or lowered:find("felon", 1, true) then
        return true
    end

    return false
end

local function teamColor(plr)
    if not plr then return Color3.fromRGB(255, 255, 255) end

    local okTeam, teamObj = pcall(function() return plr.Team end)
    if okTeam and typeof(teamObj) == "Instance" and teamObj:IsA("Team") then
        local okColor, c = pcall(function() return teamObj.TeamColor.Color end)
        if okColor and typeof(c) == "Color3" then
            return c
        end
    end

    local okTc, tc = pcall(function() return plr.TeamColor end)
    if okTc and tc then
        for _, t in ipairs(Teams:GetTeams()) do
            if t:IsA("Team") then
                local okMatch, match = pcall(function() return t.TeamColor == tc end)
                if okMatch and match then
                    local okColor, c = pcall(function() return t.TeamColor.Color end)
                    if okColor and typeof(c) == "Color3" then
                        return c
                    end
                end
            end
        end
        local okDirect, c = pcall(function() return tc.Color end)
        if okDirect and typeof(c) == "Color3" then
            return c
        end
    end

    return Color3.fromRGB(255, 255, 255)
end

local function shouldShowPlayer(plr)
    if not State.ESP.Enabled then return false, nil end
    if plr == LocalPlayer then return false, nil end
    if not isAlive(plr) then return false, nil end

    local teamName = getTeamName(plr)
    local enabled = nil

    if State.ESP.TeamToggles[teamName] ~= nil then
        enabled = State.ESP.TeamToggles[teamName]
    else
        local tl = string.lower(tostring(teamName))
        for k, v in pairs(State.ESP.TeamToggles) do
            if string.lower(tostring(k)) == tl then
                enabled = v
                break
            end
        end
    end

    if enabled == false then return false, teamName end
    -- Unknown teams default to shown unless explicitly disabled.

    if isCivilianTeam(teamName) then
        local wanted = isWanted(plr)
        if wanted and not State.ESP.ShowWantedCivilians then return false, teamName end
        if (not wanted) and not State.ESP.ShowNotWantedCivilians then return false, teamName end
        if State.ESP.WantedOnlyForCivilians and not wanted then return false, teamName end
    end

    return true, teamName
end

local function worldToViewport(pos)
    local v3, onScreen = Camera:WorldToViewportPoint(pos)
    return v3, onScreen and v3.Z > 0
end

--// Drawing ESP (players)
local function createPlayerESP(plr)
    if HUB.Drawings[plr] then return end
    local ok, err = pcall(function()
        local objects = {
            Box = Drawing.new("Square"),
            BoxOutline = Drawing.new("Square"),
            Name = Drawing.new("Text"),
            Distance = Drawing.new("Text"),
            Health = Drawing.new("Text"),
            HealthBarOutline = Drawing.new("Square"),
            HealthBarFill = Drawing.new("Square"),
            Tracer = Drawing.new("Line"),
        }

        objects.Box.Thickness = 1
        objects.Box.Filled = false
        objects.Box.Visible = false

        objects.BoxOutline.Thickness = 3
        objects.BoxOutline.Filled = false
        objects.BoxOutline.Color = Color3.new(0,0,0)
        objects.BoxOutline.Visible = false

        for _, k in ipairs({"Name","Distance","Health"}) do
            local t = objects[k]
            t.Size = 13
            t.Center = true
            t.Outline = true
            t.Font = 2
            t.Visible = false
            t.Color = Color3.fromRGB(255,255,255)
        end

        objects.HealthBarOutline.Filled = true
        objects.HealthBarOutline.Thickness = 1
        objects.HealthBarOutline.Color = Color3.new(0,0,0)
        objects.HealthBarOutline.Visible = false

        objects.HealthBarFill.Filled = true
        objects.HealthBarFill.Thickness = 1
        objects.HealthBarFill.Color = Color3.fromRGB(0,255,0)
        objects.HealthBarFill.Visible = false

        objects.Tracer.Thickness = 1
        objects.Tracer.Visible = false

        HUB.Drawings[plr] = objects
    end)
    if not ok then
        HUB.Drawings[plr] = nil
    end
end

local function removePlayerESP(plr)
    local obj = HUB.Drawings[plr]
    if not obj then return end
    for _, d in pairs(obj) do
        pcall(function() d:Remove() end)
    end
    HUB.Drawings[plr] = nil
end

local function hidePlayerESP(obj)
    if not obj then return end
    for _, d in pairs(obj) do
        pcall(function() d.Visible = false end)
    end
end

local function cleanupAllPlayerESP()
    for plr, _ in pairs(HUB.Drawings) do
        removePlayerESP(plr)
    end
    table.clear(HUB.Drawings)
end

--// Special ESP (objects by name/category)
local function newSpecialDrawing()
    local t = Drawing.new("Text")
    t.Size = 13
    t.Center = true
    t.Outline = true
    t.Font = 2
    t.Visible = false
    t.Color = Color3.fromRGB(255,255,255)
    return t
end

local function getSpecialText(inst)
    if not HUB.SpecialDrawings[inst] then
        local ok, d = pcall(newSpecialDrawing)
        if ok and d then
            HUB.SpecialDrawings[inst] = d
        else
            return nil
        end
    end
    return HUB.SpecialDrawings[inst]
end

local function removeSpecialDrawing(inst)
    local d = HUB.SpecialDrawings[inst]
    if d then
        pcall(function() d:Remove() end)
        HUB.SpecialDrawings[inst] = nil
    end
end

local function clearSpecialESP()
    for inst, _ in pairs(HUB.SpecialDrawings) do
        removeSpecialDrawing(inst)
    end
    table.clear(HUB.SpecialDrawings)
end

local function getSpecialCategory(inst)
    if not inst or not inst:IsDescendantOf(Workspace) then return nil end
    local n = string.lower(inst.Name or "")
    local cn = string.lower(inst.ClassName or "")

    if State.SpecialESP.Cameras then
        if n:find("camera", 1, true) and not n:find("camerapart", 1, true) then
            if inst:IsA("BasePart") or inst:IsA("Model") then
                return "Camera", Color3.fromRGB(80, 200, 255)
            end
        end
    end

    if State.SpecialESP.Safes then
        if n:find("safe", 1, true) and (inst:IsA("Model") or inst:IsA("BasePart") or cn:find("model", 1, true)) then
            return "Safe", Color3.fromRGB(255, 215, 90)
        end
    end

    if State.SpecialESP.MoneyPrinters then
        local isPrinterName = n:find("moneyprinter", 1, true) or n:find("money printer", 1, true)
            or (n:find("printer", 1, true) and n:find("money", 1, true))
            or n == "printer"
        if isPrinterName and (inst:IsA("Model") or inst:IsA("BasePart")) then
            return "MoneyPrinter", Color3.fromRGB(120, 255, 120)
        end
    end

    return nil
end

local function getInstancePosition(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Model") then
        if inst.PrimaryPart then return inst.PrimaryPart.Position end
        local ok, pivot = pcall(function() return inst:GetPivot().Position end)
        if ok and typeof(pivot) == "CFrame" then return pivot.Position end
        local part = inst:FindFirstChildWhichIsA("BasePart", true)
        if part then return part.Position end
    end
    return nil
end

--// Hitbox Expander
local function getPart(char, name)
    if not char then return nil end
    local p = char:FindFirstChild(name)
    if p and p:IsA("BasePart") then return p end
    return nil
end

local function cacheOriginalPartSize(part)
    if not part then return nil end
    local key = part:GetDebugId(0)
    if not HUB.HitboxCache[key] then
        HUB.HitboxCache[key] = {
            Size = part.Size,
            Transparency = part.Transparency,
            CanCollide = part.CanCollide,
            Massless = part.Massless,
        }
    end
    return key
end

local function restorePart(part)
    if not part then return end
    local key = part:GetDebugId(0)
    local orig = HUB.HitboxCache[key]
    if orig and part.Parent then
        pcall(function()
            part.Size = orig.Size
            part.Transparency = orig.Transparency
            part.CanCollide = orig.CanCollide
            part.Massless = orig.Massless
        end)
    end
end

local function restoreAllHitboxes()
    for _, plr in ipairs(Players:GetPlayers()) do
        local char = plr.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    restorePart(part)
                end
            end
        end
    end
    table.clear(HUB.HitboxCache)
end

local function applyHitboxToPlayer(plr)
    if plr == LocalPlayer then return end
    if not isAlive(plr) then return end
    local char = plr.Character
    if not char then return end

    local mult = math.clamp(tonumber(State.Hitbox.SizeMultiplier) or 1, 1, 5)

    local function expand(part, base)
        if not part or not part:IsA("BasePart") then return end
        cacheOriginalPartSize(part)
        pcall(function()
            part.Size = base * mult
            part.CanCollide = false
            part.Massless = true
            part.Transparency = math.clamp(tonumber(State.Hitbox.Transparency) or 0.7, 0, 1)
        end)
    end

    if State.Hitbox.ExpandHead then
        local head = getPart(char, "Head")
        if head then
            local key = head:GetDebugId(0)
            local orig = HUB.HitboxCache[key] and HUB.HitboxCache[key].Size or head.Size
            expand(head, orig)
        end
    else
        local head = getPart(char, "Head")
        if head then restorePart(head) end
    end

    if State.Hitbox.ExpandBody then
        for _, name in ipairs({"HumanoidRootPart", "UpperTorso", "LowerTorso", "Torso"}) do
            local part = getPart(char, name)
            if part then
                local key = part:GetDebugId(0)
                local orig = HUB.HitboxCache[key] and HUB.HitboxCache[key].Size or part.Size
                local base = orig
                if name == "HumanoidRootPart" then
                    base = Vector3.new(orig.X, math.max(orig.Y, 2), orig.Z)
                end
                expand(part, base)
            end
        end
    else
        for _, name in ipairs({"HumanoidRootPart", "UpperTorso", "LowerTorso", "Torso"}) do
            local part = getPart(char, name)
            if part then restorePart(part) end
        end
    end
end

local function updateHitboxes()
    if not State.Hitbox.Enabled then
        restoreAllHitboxes()
        return
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        applyHitboxToPlayer(plr)
    end
end

--// Silent Aim target selection (cached to avoid hook lag)
HUB.SilentAimTarget = nil
HUB.SilentAimTargetAt = 0

local function refreshSilentAimTarget()
    HUB.SilentAimTarget = nil
    if not State.SilentAim.Enabled then return nil end
    if not Camera then return nil end

    local mousePos = UIS:GetMouseLocation()
    local bestPart = nil
    local bestDist = math.huge
    local maxFov = tonumber(State.SilentAim.FOV) or 180
    local maxDist = tonumber(State.SilentAim.MaxDistance) or 1500
    local camPos = Camera.CFrame.Position
    local wantWanted = State.SilentAim.TargetWanted == true
    local wantNotWanted = State.SilentAim.TargetNotWanted == true
    local wantPolice = State.SilentAim.TargetPoliceTeams == true
    local targetHead = (State.SilentAim.TargetPart == "Head")

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and isAlive(plr) then
            local teamName = getTeamName(plr)
            local wanted = isWanted(plr)
            local police = isPoliceTeam(teamName)
            local civilian = isCivilianTeam(teamName)

            local allowed = false
            if civilian then
                if wanted and wantWanted then allowed = true end
                if (not wanted) and wantNotWanted then allowed = true end
            else
                if police and wantPolice then
                    allowed = true
                elseif wanted and wantWanted then
                    allowed = true
                elseif (not wanted) and wantNotWanted then
                    allowed = true
                end
            end

            if allowed then
                local char = plr.Character
                local part = nil
                if char then
                    if targetHead then
                        part = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
                    else
                        part = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
                    end
                end

                if part then
                    local sp, onScreen = worldToViewport(part.Position)
                    if onScreen then
                        local distFromCamera = (part.Position - camPos).Magnitude
                        if distFromCamera <= maxDist then
                            local screenDist = (Vector2.new(sp.X, sp.Y) - mousePos).Magnitude
                            if screenDist <= maxFov and screenDist < bestDist then
                                local visible = true
                                if State.SilentAim.RequireVisible then
                                    visible = false
                                    local direction = (part.Position - camPos)
                                    local params = RaycastParams.new()
                                    params.FilterType = Enum.RaycastFilterType.Exclude
                                    params.FilterDescendantsInstances = {LocalPlayer.Character}
                                    params.IgnoreWater = true
                                    local result = Workspace:Raycast(camPos, direction, params)
                                    if not result or result.Instance:IsDescendantOf(char) then
                                        visible = true
                                    end
                                end

                                if visible then
                                    bestDist = screenDist
                                    bestPart = part
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    HUB.SilentAimTarget = bestPart
    HUB.SilentAimTargetAt = tick()
    return bestPart
end

local function getSilentAimTarget()
    if not State.SilentAim.Enabled then return nil end
    -- hooks call this often; reuse the per-frame cached target
    return HUB.SilentAimTarget
end

--// Gun mod helpers
local function isAmmoName(name)
    if type(name) ~= "string" then return false end
    local n = string.lower(name)
    if n == "ammo" or n == "clip" or n == "mag" or n == "magazine" or n == "currentammo"
        or n == "ammoinclip" or n == "clipammo" or n == "magammo" or n == "remainingammo"
        or n == "storedammo" or n == "reserve" or n == "reserveammo" or n == "rounds" or n == "bullets"
        or n == "clipcurrent" or n == "magcurrent" or n == "ammocount" then
        return true
    end
    if n:find("ammo", 1, true) or n:find("clip", 1, true) or n:find("magazine", 1, true) or n:find("bullet", 1, true) then
        return true
    end
    return false
end

local function isMaxAmmoName(name)
    if type(name) ~= "string" then return false end
    local n = string.lower(name)
    return n:find("max", 1, true) or n:find("capacity", 1, true) or n:find("reserve", 1, true)
        or n:find("total", 1, true) or n:find("stored", 1, true) or n:find("stock", 1, true)
end

local function isRecoilName(name)
    if type(name) ~= "string" then return false end
    local n = string.lower(name)
    return n:find("recoil", 1, true) or n:find("kick", 1, true) or n:find("kickback", 1, true)
        or n:find("camkick", 1, true) or n:find("viewkick", 1, true) or n:find("gunkick", 1, true)
        or n:find("aimpunch", 1, true)
end

local function isSpreadName(name)
    if type(name) ~= "string" then return false end
    local n = string.lower(name)
    return n:find("spread", 1, true) or n:find("bloom", 1, true) or n:find("inaccuracy", 1, true)
        or n:find("deviation", 1, true) or n:find("dispersion", 1, true)
end

local function isFireDelayName(name)
    if type(name) ~= "string" then return false end
    local n = string.lower(name)
    return n:find("firerate", 1, true) or n:find("fire_rate", 1, true) or n:find("cooldown", 1, true)
        or n:find("shotdelay", 1, true) or n:find("fire_delay", 1, true) or n:find("refire", 1, true)
        or n:find("shotcooldown", 1, true)
end

--// Hit sounds
local HitSoundIds = {
    ["Rust Headshot"] = "rbxassetid://138750331387064",
    ["Rust Body"] = "rbxassetid://92724290372559",
    ["Normal"] = "rbxassetid://139520673393967",
    ["Minecraft Bow Crit"] = "rbxassetid://135478009117226",
    ["TF2 Crit"] = "rbxassetid://137392628136734",
    ["Other"] = "rbxassetid://135119591308242",
    ["Retro"] = "rbxassetid://109681634329245",
}

local hitSoundFolder
local hitSoundTemplate
local lastHitSoundTime = 0

local function ensureHitSound()
    if not hitSoundFolder or not hitSoundFolder.Parent then
        hitSoundFolder = Instance.new("Folder")
        hitSoundFolder.Name = "__VesperHitSound"
        local parent = nil
        pcall(function()
            if gethui then parent = gethui() end
        end)
        if not parent then
            parent = LocalPlayer:FindFirstChildOfClass("PlayerGui") or Workspace
        end
        hitSoundFolder.Parent = parent
    end
    if not hitSoundTemplate or not hitSoundTemplate.Parent then
        hitSoundTemplate = Instance.new("Sound")
        hitSoundTemplate.Name = "HitSound"
        hitSoundTemplate.Volume = 2
        hitSoundTemplate.RollOffMaxDistance = 10000
        hitSoundTemplate.Parent = hitSoundFolder
    end
    local mode = State.Misc.HitSoundMode
    local id = HitSoundIds[mode]
    if mode == "Custom" then
        local raw = tostring(State.Misc.CustomHitSoundId or "")
        raw = raw:gsub("%s+", "")
        if raw ~= "" then
            if not raw:find("rbxassetid://", 1, true) then
                raw = "rbxassetid://" .. raw
            end
            id = raw
        end
    end
    if id then
        hitSoundTemplate.SoundId = id
    end
    return hitSoundTemplate
end

local function playHitSound()
    if not State.Misc.HitSoundEnabled then return end
    local now = tick()
    if now - lastHitSoundTime < 0.03 then return end
    lastHitSoundTime = now
    local s = ensureHitSound()
    if not s then return end
    pcall(function()
        s:Stop()
        s.TimePosition = 0
        s:Play()
    end)
end

local function isHitLikeSound(sound)
    if not sound or not sound:IsA("Sound") then return false end
    local n = string.lower(sound.Name or "")
    local id = string.lower(sound.SoundId or "")
    if n:find("hit", 1, true) or n:find("hitsound", 1, true) or n:find("damage", 1, true)
        or n:find("impact", 1, true) or n:find("marker", 1, true) or n:find("headshot", 1, true)
        or n:find("kill", 1, true) or n:find("crit", 1, true) then
        return true
    end
    return false
end

--// Unified metatable hooks (silent aim + gun mods + hit sounds)
local function setupHooks()
    if HUB.Originals.HooksDone then return end
    HUB.Originals.HooksDone = true

    local mt = getrawmetatable and getrawmetatable(game)
    if not mt then return end
    if not (hookmetamethod and newcclosure) then return end

    local readonly = isreadonly and isreadonly(mt) or false
    if setreadonly then pcall(setreadonly, mt, false) end

    local oldIndex = mt.__index
    local oldNewIndex = mt.__newindex
    local oldNamecall = mt.__namecall

    HUB.Originals._oldIndex = oldIndex
    HUB.Originals._oldNewIndex = oldNewIndex
    HUB.Originals._oldNamecall = oldNamecall
    HUB.Originals._mt = mt
    HUB.Originals._readonly = readonly

    local mouse = nil
    pcall(function() mouse = LocalPlayer:GetMouse() end)

    mt.__index = newcclosure(function(self, key)
        -- Silent aim: mouse redirect
        if not isExecutorCall() and State.SilentAim.Enabled and mouse and self == mouse then
            local targetPart = getSilentAimTarget()
            if targetPart then
                if key == "Hit" then
                    return CFrame.new(targetPart.Position)
                elseif key == "Target" then
                    return targetPart
                elseif key == "UnitRay" then
                    local origin = Camera.CFrame.Position
                    local direction = (targetPart.Position - origin).Unit
                    return Ray.new(origin, direction)
                end
            end
        end

        -- Gun mod property reads
        if not isExecutorCall() and typeof(key) == "string" then
            local lk = string.lower(key)

            if (State.GunMods.NoRecoil or State.Rage.NoRecoil) and (lk:find("recoil", 1, true) or lk:find("kickback", 1, true) or lk:find("camerakick", 1, true) or lk:find("viewkick", 1, true) or lk:find("gunkick", 1, true) or lk:find("aimpunch", 1, true)) then
                local v = oldIndex(self, key)
                if typeof(v) == "number" then return 0 end
                if typeof(v) == "Vector2" then return Vector2.zero end
                if typeof(v) == "Vector3" then return Vector3.zero end
                if typeof(v) == "CFrame" then return CFrame.new() end
            end

            if State.GunMods.NoSpread and (lk:find("spread", 1, true) or lk:find("bloom", 1, true) or lk:find("inaccuracy", 1, true) or lk:find("dispersion", 1, true) or lk:find("deviation", 1, true)) then
                local v = oldIndex(self, key)
                if typeof(v) == "number" then return 0 end
                if typeof(v) == "Vector2" then return Vector2.zero end
                if typeof(v) == "Vector3" then return Vector3.zero end
            end

            if State.GunMods.InfiniteAmmo and isAmmoName(lk) then
                local v = oldIndex(self, key)
                if typeof(v) == "number" then
                    if isMaxAmmoName(lk) then
                        return math.max(v, 9999)
                    end
                    return 9999
                end
            end
        end

        return oldIndex(self, key)
    end)

    mt.__newindex = newcclosure(function(self, key, value)
        if not isExecutorCall() and typeof(key) == "string" then
            local lk = string.lower(key)

            if (State.GunMods.NoRecoil or State.Rage.NoRecoil) and (lk:find("recoil", 1, true) or lk:find("kickback", 1, true) or lk:find("camerakick", 1, true) or lk:find("viewkick", 1, true) or lk:find("gunkick", 1, true) or lk:find("aimpunch", 1, true)) then
                if typeof(value) == "number" then return oldNewIndex(self, key, 0) end
                if typeof(value) == "Vector2" then return oldNewIndex(self, key, Vector2.zero) end
                if typeof(value) == "Vector3" then return oldNewIndex(self, key, Vector3.zero) end
                if typeof(value) == "CFrame" then return oldNewIndex(self, key, CFrame.new()) end
            end

            if State.GunMods.NoSpread and (lk:find("spread", 1, true) or lk:find("bloom", 1, true) or lk:find("inaccuracy", 1, true) or lk:find("dispersion", 1, true) or lk:find("deviation", 1, true)) then
                if typeof(value) == "number" then return oldNewIndex(self, key, 0) end
                if typeof(value) == "Vector2" then return oldNewIndex(self, key, Vector2.zero) end
                if typeof(value) == "Vector3" then return oldNewIndex(self, key, Vector3.zero) end
            end

            if State.GunMods.InfiniteAmmo and isAmmoName(lk) and typeof(value) == "number" then
                if isMaxAmmoName(lk) then
                    return oldNewIndex(self, key, math.max(value, 9999))
                end
                return oldNewIndex(self, key, math.max(value, 1))
            end
        end

        return oldNewIndex(self, key, value)
    end)

    mt.__namecall = newcclosure(function(self, ...)
        local method = ""
        if getnamecallmethod then
            local okM, m = pcall(getnamecallmethod)
            if okM and type(m) == "string" then method = m end
        end
        local lm = string.lower(method)
        local args = {...}

        if not isExecutorCall() then
            -- Silent aim: ray methods
            if State.SilentAim.Enabled then
                local targetPart = getSilentAimTarget()
                if targetPart then
                    local origin = Camera.CFrame.Position
                    local direction = (targetPart.Position - origin)

                    if self == Workspace then
                        if lm == "raycast" then
                            args[1] = origin
                            args[2] = direction.Unit * (direction.Magnitude + 500)
                            return oldNamecall(self, unpack(args))
                        elseif (lm == "findpartonraywithignorelist" or lm == "findpartonraywithwhitelist" or lm == "findpartonray") and typeof(args[1]) == "Ray" then
                            args[1] = Ray.new(origin, direction.Unit * 1000)
                            return oldNamecall(self, unpack(args))
                        end
                    end
                end
            end

            -- Gun mods: rapid fire (duplicate FireServer for weapon-like remotes)
            if State.GunMods.RapidFire and lm == "fireserver" and typeof(self) == "Instance" and self:IsA("RemoteEvent") then
                local n = math.clamp(math.floor(tonumber(State.GunMods.RapidFireShots) or 1), 1, 120)
                local remoteName = string.lower(self.Name or "")
                local parentName = string.lower((self.Parent and self.Parent.Name) or "")
                local fullName = string.lower(self:GetFullName())
                local isLikelyWeaponRemote = remoteName:find("shoot", 1, true) or remoteName:find("fire", 1, true)
                    or remoteName:find("shot", 1, true) or remoteName:find("bullet", 1, true)
                    or remoteName:find("gun", 1, true) or remoteName:find("attack", 1, true)
                    or remoteName:find("projectile", 1, true) or remoteName:find("damage", 1, true)
                    or remoteName:find("hit", 1, true) or remoteName:find("swing", 1, true)
                    or parentName:find("gun", 1, true) or parentName:find("weapon", 1, true) or parentName:find("tool", 1, true)
                    or fullName:find("weapon", 1, true) or fullName:find("gun", 1, true)

                if isLikelyWeaponRemote and n > 1 then
                    local ret = nil
                    local extra = n - 1
                    ret = oldNamecall(self, unpack(args))
                    -- fire extras async so we don't hard-lag the main shot call
                    task.spawn(function()
                        for _ = 1, extra do
                            pcall(oldNamecall, self, unpack(args))
                        end
                    end)
                    return ret
                end
            end

            -- Gun mods: also multiply InvokeServer for some weapon remotes
            if State.GunMods.RapidFire and lm == "invokeserver" and typeof(self) == "Instance" and self:IsA("RemoteFunction") then
                local n = math.clamp(math.floor(tonumber(State.GunMods.RapidFireShots) or 1), 1, 120)
                local remoteName = string.lower(self.Name or "")
                local isLikelyWeaponRemote = remoteName:find("shoot", 1, true) or remoteName:find("fire", 1, true)
                    or remoteName:find("shot", 1, true) or remoteName:find("bullet", 1, true)
                    or remoteName:find("gun", 1, true) or remoteName:find("attack", 1, true)
                if isLikelyWeaponRemote and n > 1 then
                    local ret = oldNamecall(self, unpack(args))
                    local extra = n - 1
                    task.spawn(function()
                        for _ = 1, extra do
                            pcall(oldNamecall, self, unpack(args))
                        end
                    end)
                    return ret
                end
            end

            -- Infinite ammo via GetAttribute
            if State.GunMods.InfiniteAmmo and lm == "getattribute" then
                local attr = args[1]
                if typeof(attr) == "string" and isAmmoName(attr) then
                    return 9999
                end
            end

            -- No recoil/spread via GetAttribute
            if (State.GunMods.NoSpread or State.GunMods.NoRecoil or State.Rage.NoRecoil) and lm == "getattribute" then
                local attr = args[1]
                if typeof(attr) == "string" then
                    local as = string.lower(attr)
                    if (State.GunMods.NoRecoil or State.Rage.NoRecoil) and (as:find("recoil", 1, true) or as:find("kick", 1, true) or as:find("aimpunch", 1, true)) then
                        return 0
                    end
                    if State.GunMods.NoSpread and (as:find("spread", 1, true) or as:find("bloom", 1, true) or as:find("inaccuracy", 1, true) or as:find("dispersion", 1, true)) then
                        return 0
                    end
                end
            end

            -- Hit sound replacement (swallow "hit-like" sounds and play custom)
            if State.Misc.HitSoundEnabled and typeof(self) == "Instance" and self:IsA("Sound") and lm == "play" then
                if isHitLikeSound(self) then
                    task.defer(playHitSound)
                    return nil
                end
            end
        end

        return oldNamecall(self, unpack(args))
    end)

    if setreadonly then pcall(setreadonly, mt, readonly) end

    HUB.Originals.RestoreHooks = function()
        pcall(function()
            local m = HUB.Originals._mt
            if not m then return end
            if setreadonly then setreadonly(m, false) end
            if HUB.Originals._oldIndex then m.__index = HUB.Originals._oldIndex end
            if HUB.Originals._oldNewIndex then m.__newindex = HUB.Originals._oldNewIndex end
            if HUB.Originals._oldNamecall then m.__namecall = HUB.Originals._oldNamecall end
            if setreadonly then setreadonly(m, HUB.Originals._readonly) end
        end)
    end
end

--// Gun stat patching (instance values + attributes + GC tables)
HUB.GunTableCache = HUB.GunTableCache or setmetatable({}, {__mode = "k"})
HUB.LastGCScan = HUB.LastGCScan or 0

local function patchInstanceStats(inst)
    if not inst or not inst.Parent then return end

    pcall(function()
        local attrs = inst:GetAttributes()
        for k, v in pairs(attrs) do
            if type(v) == "number" then
                if (State.GunMods.NoRecoil or State.Rage.NoRecoil) and isRecoilName(k) then
                    inst:SetAttribute(k, 0)
                end
                if State.GunMods.NoSpread and isSpreadName(k) then
                    inst:SetAttribute(k, 0)
                end
                if State.GunMods.InfiniteAmmo and isAmmoName(k) then
                    inst:SetAttribute(k, 9999)
                end
                if State.GunMods.RapidFire and isFireDelayName(k) and v > 0.03 then
                    inst:SetAttribute(k, 0.03)
                end
            end
        end
    end)

    if inst:IsA("NumberValue") or inst:IsA("IntValue") then
        local name = inst.Name
        if (State.GunMods.NoRecoil or State.Rage.NoRecoil) and isRecoilName(name) then
            pcall(function() inst.Value = 0 end)
        end
        if State.GunMods.NoSpread and isSpreadName(name) then
            pcall(function() inst.Value = 0 end)
        end
        if State.GunMods.InfiniteAmmo and isAmmoName(name) then
            pcall(function()
                if isMaxAmmoName(name) then
                    inst.Value = math.max(inst.Value, 9999)
                else
                    inst.Value = 9999
                end
            end)
        end
        if State.GunMods.RapidFire and isFireDelayName(name) then
            pcall(function()
                if inst.Value > 0.03 then inst.Value = 0.03 end
            end)
        end
    end
end

local function patchWeaponContainers()
    if HUB._unloaded then return end
    if not (State.GunMods.NoRecoil or State.Rage.NoRecoil or State.GunMods.NoSpread or State.GunMods.InfiniteAmmo or State.GunMods.RapidFire) then
        return
    end

    local containers = {}
    local char = LocalPlayer.Character
    if char then table.insert(containers, char) end
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack") or LocalPlayer:FindFirstChild("Backpack")
    if backpack then table.insert(containers, backpack) end

    for _, name in ipairs({"Guns", "Weapons", "Tools", "Inventory", "Loadout"}) do
        local f = LocalPlayer:FindFirstChild(name)
        if f then table.insert(containers, f) end
    end

    if Camera then
        for _, name in ipairs({"Viewmodel", "ViewModel", "Arms", "Gun", "Weapon", "FakeArms"}) do
            local f = Camera:FindFirstChild(name)
            if f then table.insert(containers, f) end
        end
    end

    for _, container in ipairs(containers) do
        pcall(function()
            patchInstanceStats(container)
            for _, inst in ipairs(container:GetDescendants()) do
                patchInstanceStats(inst)
            end
        end)
    end
end

local function isWeaponTable(obj)
    if type(obj) ~= "table" then return false end
    -- quick checks for common weapon stat keys
    if rawget(obj, "Ammo") ~= nil or rawget(obj, "ammo") ~= nil
        or rawget(obj, "Clip") ~= nil or rawget(obj, "clip") ~= nil
        or rawget(obj, "Recoil") ~= nil or rawget(obj, "recoil") ~= nil
        or rawget(obj, "Spread") ~= nil or rawget(obj, "spread") ~= nil
        or rawget(obj, "MaxAmmo") ~= nil or rawget(obj, "ClipSize") ~= nil
        or rawget(obj, "FireRate") ~= nil or rawget(obj, "firerate") ~= nil
        or rawget(obj, "Cooldown") ~= nil or rawget(obj, "cooldown") ~= nil then
        return true
    end
    return false
end

local function patchGunTable(obj)
    local noRecoil = (State.GunMods.NoRecoil or State.Rage.NoRecoil)
    local noSpread = State.GunMods.NoSpread
    local infAmmo = State.GunMods.InfiniteAmmo
    local rapidFire = State.GunMods.RapidFire
    if not (noRecoil or noSpread or infAmmo or rapidFire) then return end
    if type(obj) ~= "table" then return end

    if noRecoil then
        for _, k in ipairs({"Recoil", "recoil", "MaxRecoil", "MinRecoil", "RecoilControl", "CameraRecoil", "Kickback", "kickback", "GunKick", "ViewKick", "AimRecoil", "VerticalRecoil", "HorizontalRecoil", "RecoilX", "RecoilY"}) do
            local v = rawget(obj, k)
            if type(v) == "number" and v ~= 0 then pcall(rawset, obj, k, 0) end
            if type(v) == "Vector2" then pcall(rawset, obj, k, Vector2.zero) end
            if type(v) == "Vector3" then pcall(rawset, obj, k, Vector3.zero) end
            if type(v) == "table" then
                for kk, vv in pairs(v) do
                    if type(vv) == "number" then pcall(function() v[kk] = 0 end) end
                end
            end
        end
    end

    if noSpread then
        for _, k in ipairs({"Spread", "spread", "MaxSpread", "MinSpread", "Bloom", "bloom", "Inaccuracy", "inaccuracy", "Deviation", "Dispersion", "SpreadIncrease", "Accuracy", "MinAccuracy", "MaxAccuracy"}) do
            local v = rawget(obj, k)
            if type(v) == "number" then
                local lk = string.lower(k)
                if lk:find("accuracy", 1, true) then
                    -- higher accuracy is usually better; force to a sane high value
                    if v < 100 then pcall(rawset, obj, k, 100) end
                elseif v ~= 0 then
                    pcall(rawset, obj, k, 0)
                end
            end
            if type(v) == "Vector2" then pcall(rawset, obj, k, Vector2.zero) end
            if type(v) == "Vector3" then pcall(rawset, obj, k, Vector3.zero) end
        end
    end

    if infAmmo then
        for _, k in ipairs({"Ammo", "ammo", "Clip", "clip", "Mag", "mag", "Magazine", "magazine", "CurrentAmmo", "AmmoInClip", "ClipAmmo", "Rounds", "Bullets", "LoadedAmmo", "ClipCurrent"}) do
            local v = rawget(obj, k)
            if type(v) == "number" and v < 9999 then pcall(rawset, obj, k, 9999) end
        end
        for _, k in ipairs({"MaxAmmo", "maxAmmo", "ClipSize", "clipSize", "MaxClip", "MaxMag", "MagazineSize", "Capacity", "ReserveAmmo", "StoredAmmo", "MaxReserve", "Reserve"}) do
            local v = rawget(obj, k)
            if type(v) == "number" and v < 9999 then pcall(rawset, obj, k, 9999) end
        end
    end

    if rapidFire then
        for _, k in ipairs({"FireRate", "firerate", "Cooldown", "cooldown", "ShotCooldown", "FireDelay", "ShotDelay", "Delay", "RefireTime", "RPMDelay", "TimeBetweenShots"}) do
            local v = rawget(obj, k)
            if type(v) == "number" and v > 0.03 then pcall(rawset, obj, k, 0.03) end
        end
    end
end

local function patchGunTables(forceScan)
    if HUB._unloaded then return end
    if not (getgc and type(getgc) == "function") then return end

    local noRecoil = (State.GunMods.NoRecoil or State.Rage.NoRecoil)
    local noSpread = State.GunMods.NoSpread
    local infAmmo = State.GunMods.InfiniteAmmo
    local rapidFire = State.GunMods.RapidFire
    if not (noRecoil or noSpread or infAmmo or rapidFire) then return end

    local now = tick()
    local shouldScan = forceScan == true or (now - (HUB.LastGCScan or 0) > 10)

    if shouldScan then
        HUB.LastGCScan = now
        local ok, gc = pcall(getgc, true)
        if ok and type(gc) == "table" then
            for _, obj in ipairs(gc) do
                if type(obj) == "table" and isWeaponTable(obj) then
                    HUB.GunTableCache[obj] = true
                    pcall(patchGunTable, obj)
                end
            end
        end
    end

    -- Patch cached tables (cheap)
    for obj, _ in pairs(HUB.GunTableCache) do
        if type(obj) == "table" then
            pcall(patchGunTable, obj)
        else
            HUB.GunTableCache[obj] = nil
        end
    end
end

--// Anti-aim (spin character, not camera)
local antiAimConn
local function setAntiAim(enabled)
    State.Rage.AntiAim = enabled
    if antiAimConn then
        pcall(function() antiAimConn:Disconnect() end)
        antiAimConn = nil
    end

    if not enabled then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and HUB.Desync.OriginalAutoRotate ~= nil then
            pcall(function() hum.AutoRotate = HUB.Desync.OriginalAutoRotate end)
        end
        HUB.Desync.Active = false
        HUB.Desync.OriginalAutoRotate = nil
        return
    end

    local angle = 0
    antiAimConn = RunService.RenderStepped:Connect(function(dt)
        if HUB._unloaded or not State.Rage.AntiAim then return end
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not (hrp and hum and hum.Health > 0) then return end

        if HUB.Desync.OriginalAutoRotate == nil then
            HUB.Desync.OriginalAutoRotate = hum.AutoRotate
        end
        pcall(function() hum.AutoRotate = false end)

        local speed = tonumber(State.Rage.AntiAimSpeed) or 12
        if State.Rage.AntiAimMode == "Jitter" then
            angle = (math.random(0, 1) == 0) and -90 or 90
            local cf = hrp.CFrame
            hrp.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, math.rad(angle) + math.rad((tick() * 60) % 360), 0)
        else
            angle = (angle + (speed * dt * 60)) % 360
            local pos = hrp.Position
            hrp.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(angle), 0)
        end
    end)
    addConn(antiAimConn)
end

--// Bhop
local bhopConn
local function setBhop(enabled)
    State.Rage.Bhop = enabled
    if bhopConn then
        pcall(function() bhopConn:Disconnect() end)
        bhopConn = nil
    end
    if not enabled then return end

    bhopConn = RunService.Stepped:Connect(function()
        if HUB._unloaded or not State.Rage.Bhop then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return end

        local moving = hum.MoveDirection.Magnitude > 0.05
        if moving then
            local state = hum:GetState()
            local grounded = state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed or state == Enum.HumanoidStateType.None
            if grounded then
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
            elseif hum.FloorMaterial ~= Enum.Material.Air and state ~= Enum.HumanoidStateType.Freefall then
                hum.Jump = true
            end
        end
    end)
    addConn(bhopConn)
end

--// Xray (transparency for world parts)
local function cachePartProps(part)
    local id = part:GetDebugId(0)
    if HUB.OriginalPartProps[id] then return end
    HUB.OriginalPartProps[id] = {
        LocalTransparencyModifier = part.LocalTransparencyModifier,
    }
end

local function applyXrayToPart(part)
    if not (part and part:IsA("BasePart")) then return end
    if not State.Misc.XrayEnabled then return end
    local char = LocalPlayer.Character
    if char and part:IsDescendantOf(char) then return end
    cachePartProps(part)
    local t = math.clamp(tonumber(State.Misc.XrayTransparency) or 0.5, 0, 1)
    pcall(function()
        part.LocalTransparencyModifier = t
    end)
end

local function restoreXray()
    for _, inst in ipairs(Workspace:GetDescendants()) do
        if inst:IsA("BasePart") then
            local orig = HUB.OriginalPartProps[inst:GetDebugId(0)]
            if orig then
                pcall(function()
                    inst.LocalTransparencyModifier = orig.LocalTransparencyModifier
                end)
            end
        end
    end
    for k, v in pairs(HUB.OriginalPartProps) do
        if type(v) == "table" and v.LocalTransparencyModifier ~= nil and v.Material == nil and v.Color == nil then
            HUB.OriginalPartProps[k] = nil
        end
    end
end

local function setXray(enabled)
    State.Misc.XrayEnabled = enabled
    if not enabled then
        restoreXray()
        return
    end
    for _, inst in ipairs(Workspace:GetDescendants()) do
        if inst:IsA("BasePart") then
            applyXrayToPart(inst)
        end
    end
end

local function updateXrayTransparency()
    if not State.Misc.XrayEnabled then return end
    local t = math.clamp(tonumber(State.Misc.XrayTransparency) or 0.5, 0, 1)
    for _, inst in ipairs(Workspace:GetDescendants()) do
        if inst:IsA("BasePart") then
            local char = LocalPlayer.Character
            if not (char and inst:IsDescendantOf(char)) then
                local orig = HUB.OriginalPartProps[inst:GetDebugId(0)]
                if orig then
                    pcall(function() inst.LocalTransparencyModifier = t end)
                end
            end
        end
    end
end

--// Hit sound watcher (damage-based trigger)
local function bindHumanoidHitWatcher(plr)
    if plr == LocalPlayer then return end
    local function onChar(char)
        local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
        if not hum then return end
        local lastHp = hum.Health
        addConn(hum.HealthChanged:Connect(function(hp)
            if not State.Misc.HitSoundEnabled then
                lastHp = hp
                return
            end
            if hp < lastHp and (lastHp - hp) > 0.01 then
                playHitSound()
            end
            lastHp = hp
        end))
    end
    if plr.Character then task.spawn(onChar, plr.Character) end
    addConn(plr.CharacterAdded:Connect(onChar))
end

--// Chams
local function clearChamForCharacter(char)
    local rec = HUB.ChamObjects[char]
    if not rec then return end
    if rec.Highlight then pcall(function() rec.Highlight:Destroy() end) end
    if rec.WeaponHighlights then
        for _, h in pairs(rec.WeaponHighlights) do
            pcall(function() h:Destroy() end)
        end
    end
    HUB.ChamObjects[char] = nil
end

local function clearAllChams()
    for char, _ in pairs(HUB.ChamObjects) do
        clearChamForCharacter(char)
    end
    table.clear(HUB.ChamObjects)
end

local function materialFromName(name)
    if name == "Neon" then return Enum.Material.Neon end
    return Enum.Material.ForceField
end

local function ensureHighlight(parent, name)
    local h = parent:FindFirstChild(name)
    if h and h:IsA("Highlight") then return h end
    if h then pcall(function() h:Destroy() end) end
    h = Instance.new("Highlight")
    h.Name = name
    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    h.Parent = parent
    return h
end

local function updateWeaponChamsForChar(char)
    local rec = HUB.ChamObjects[char]
    if not rec then return end
    rec.WeaponHighlights = rec.WeaponHighlights or {}

    if not (State.Chams.Enabled and State.Chams.WeaponEnabled) then
        for inst, h in pairs(rec.WeaponHighlights) do
            pcall(function() h:Destroy() end)
            rec.WeaponHighlights[inst] = nil
        end
        return
    end

    for _, tool in ipairs(char:GetChildren()) do
        if tool:IsA("Tool") then
            local h = rec.WeaponHighlights[tool]
            if not h or not h.Parent then
                h = ensureHighlight(tool, "__VesperWeaponCham")
                rec.WeaponHighlights[tool] = h
            end
            h.FillColor = State.Chams.WeaponColor
            h.OutlineColor = State.Chams.WeaponColor
            h.FillTransparency = math.clamp(tonumber(State.Chams.WeaponTransparency) or 0.1, 0, 1)
            h.OutlineTransparency = 0
            h.Adornee = tool
        end
    end

    for inst, h in pairs(rec.WeaponHighlights) do
        if not (inst and inst.Parent == char and inst:IsA("Tool")) then
            pcall(function() h:Destroy() end)
            rec.WeaponHighlights[inst] = nil
        end
    end
end

local function applyChamsToPlayer(plr)
    if plr == LocalPlayer then return end
    local char = plr.Character
    if not char then return end

    if not State.Chams.Enabled then
        clearChamForCharacter(char)
        return
    end

    local rec = HUB.ChamObjects[char] or {}
    HUB.ChamObjects[char] = rec

    if State.Chams.BodyEnabled then
        local h = rec.Highlight
        if not h or not h.Parent then
            h = ensureHighlight(char, "__VesperBodyCham")
            rec.Highlight = h
        end
        h.Adornee = char
        h.FillColor = State.Chams.BodyColor
        h.OutlineColor = State.Chams.BodyColor
        h.FillTransparency = math.clamp(tonumber(State.Chams.BodyTransparency) or 0.2, 0, 1)
        h.OutlineTransparency = 0
    else
        if rec.Highlight then
            pcall(function() rec.Highlight:Destroy() end)
            rec.Highlight = nil
        end
    end

    updateWeaponChamsForChar(char)

    if State.Chams.WeaponEnabled then
        for _, tool in ipairs(char:GetChildren()) do
            if tool:IsA("Tool") then
                for _, p in ipairs(tool:GetDescendants()) do
                    if p:IsA("BasePart") then
                        local id = p:GetDebugId(0)
                        HUB.OriginalPartProps[id] = HUB.OriginalPartProps[id] or {}
                        if HUB.OriginalPartProps[id].Material == nil then
                            HUB.OriginalPartProps[id].Material = p.Material
                            HUB.OriginalPartProps[id].Color = p.Color
                        end
                        pcall(function()
                            p.Material = materialFromName(State.Chams.WeaponMaterial)
                            p.Color = State.Chams.WeaponColor
                        end)
                    end
                end
            end
        end
    end
end

local function refreshAllChams()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            applyChamsToPlayer(plr)
        end
    end
end

--// UI (Rayfield)
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
    Name = "Vesper Hub",
    LoadingTitle = "Vesper Hub",
    LoadingSubtitle = "by vesper",
    ConfigurationSaving = {
        Enabled = false,
    },
    Discord = {
        Enabled = false,
        Invite = "xA3yfVAJZh",
        RememberJoins = false
    },
    KeySystem = false,
})

local TabESP = Window:CreateTab("ESP", 4483362458)
local TabSilent = Window:CreateTab("Silent Aim", 4483362458)
local TabRage = Window:CreateTab("Rage", 4483362458)
local TabGunMods = Window:CreateTab("Gun Mods", 4483362458)
local TabChams = Window:CreateTab("Chams", 4483362458)
local TabMisc = Window:CreateTab("Misc", 4483362458)

-- ESP Tab
TabESP:CreateSection("Player ESP")
TabESP:CreateToggle({
    Name = "Enable ESP",
    CurrentValue = State.ESP.Enabled,
    Flag = "ESP_Enabled",
    Callback = function(v)
        State.ESP.Enabled = v
        if not v then
            for _, obj in pairs(HUB.Drawings) do hidePlayerESP(obj) end
        end
    end
})

TabESP:CreateToggle({
    Name = "Names",
    CurrentValue = State.ESP.Names,
    Flag = "ESP_Names",
    Callback = function(v) State.ESP.Names = v end
})
TabESP:CreateToggle({
    Name = "Distance",
    CurrentValue = State.ESP.Distance,
    Flag = "ESP_Distance",
    Callback = function(v) State.ESP.Distance = v end
})
TabESP:CreateToggle({
    Name = "Health",
    CurrentValue = State.ESP.Health,
    Flag = "ESP_Health",
    Callback = function(v) State.ESP.Health = v end
})
TabESP:CreateSlider({
    Name = "Max ESP Distance",
    Range = {100, 10000},
    Increment = 50,
    Suffix = " studs",
    CurrentValue = State.ESP.MaxDistance,
    Flag = "ESP_MaxDistance",
    Callback = function(v) State.ESP.MaxDistance = v end
})

TabESP:CreateSection("Team Filters")
local teamOrder = {
    "Crook", "Arms Dealer", "Heavy Arms Dealer", "Car Dealer", "Taxi Driver",
    "Luxury Car Dealer", "Civilian", "Bus Driver", "Highway Maintenance",
    "Police", "MI5", "Guard", "Paramedic", "Military"
}
for _, teamName in ipairs(teamOrder) do
    TabESP:CreateToggle({
        Name = teamName .. " ESP",
        CurrentValue = State.ESP.TeamToggles[teamName] == true,
        Flag = "ESP_Team_" .. teamName:gsub("%s+", "_"),
        Callback = function(v)
            State.ESP.TeamToggles[teamName] = v
            if teamName == "Taxi Driver" then
                State.ESP.TeamToggles["Taxi driver"] = v
            end
        end
    })
end

TabESP:CreateSection("Civilian Wanted Filter")
TabESP:CreateToggle({
    Name = "Show Wanted Civilians",
    CurrentValue = State.ESP.ShowWantedCivilians,
    Flag = "ESP_ShowWantedCivilians",
    Callback = function(v) State.ESP.ShowWantedCivilians = v end
})
TabESP:CreateToggle({
    Name = "Show Not Wanted Civilians",
    CurrentValue = State.ESP.ShowNotWantedCivilians,
    Flag = "ESP_ShowNotWantedCivilians",
    Callback = function(v) State.ESP.ShowNotWantedCivilians = v end
})
TabESP:CreateToggle({
    Name = "Wanted Only (Civilians)",
    CurrentValue = State.ESP.WantedOnlyForCivilians,
    Flag = "ESP_WantedOnlyCivilians",
    Callback = function(v) State.ESP.WantedOnlyForCivilians = v end
})

TabESP:CreateSection("Special ESP")
TabESP:CreateToggle({
    Name = "Cameras ESP",
    CurrentValue = State.SpecialESP.Cameras,
    Flag = "ESP_Cameras",
    Callback = function(v)
        State.SpecialESP.Cameras = v
        if not v then clearSpecialESP() end
    end
})
TabESP:CreateToggle({
    Name = "Safes ESP",
    CurrentValue = State.SpecialESP.Safes,
    Flag = "ESP_Safes",
    Callback = function(v)
        State.SpecialESP.Safes = v
        if not v then clearSpecialESP() end
    end
})
TabESP:CreateToggle({
    Name = "MoneyPrinters ESP",
    CurrentValue = State.SpecialESP.MoneyPrinters,
    Flag = "ESP_Printers",
    Callback = function(v)
        State.SpecialESP.MoneyPrinters = v
        if not v then clearSpecialESP() end
    end
})
TabESP:CreateSlider({
    Name = "Special ESP Distance",
    Range = {100, 10000},
    Increment = 50,
    Suffix = " studs",
    CurrentValue = State.SpecialESP.MaxDistance,
    Flag = "ESP_SpecialMaxDistance",
    Callback = function(v) State.SpecialESP.MaxDistance = v end
})

-- Silent Aim Tab
TabSilent:CreateSection("Silent Aim (not aimbot / no cam lock)")
TabSilent:CreateToggle({
    Name = "Enable Silent Aim",
    CurrentValue = State.SilentAim.Enabled,
    Flag = "SA_Enabled",
    Callback = function(v) State.SilentAim.Enabled = v end
})
TabSilent:CreateSlider({
    Name = "FOV",
    Range = {10, 500},
    Increment = 5,
    Suffix = " px",
    CurrentValue = State.SilentAim.FOV,
    Flag = "SA_FOV",
    Callback = function(v) State.SilentAim.FOV = v end
})
TabSilent:CreateSlider({
    Name = "Max Distance",
    Range = {50, 5000},
    Increment = 25,
    Suffix = " studs",
    CurrentValue = State.SilentAim.MaxDistance,
    Flag = "SA_MaxDistance",
    Callback = function(v) State.SilentAim.MaxDistance = v end
})
TabSilent:CreateDropdown({
    Name = "Target Part",
    Options = {"Head", "Body (HRP)"},
    CurrentOption = {"Head"},
    MultipleOptions = false,
    Flag = "SA_TargetPart",
    Callback = function(opt)
        local v = (typeof(opt) == "table" and opt[1]) or opt
        State.SilentAim.TargetPart = (v == "Body (HRP)") and "HumanoidRootPart" or "Head"
    end
})
TabSilent:CreateToggle({
    Name = "Target Wanted",
    CurrentValue = State.SilentAim.TargetWanted,
    Flag = "SA_TargetWanted",
    Callback = function(v) State.SilentAim.TargetWanted = v end
})
TabSilent:CreateToggle({
    Name = "Target Not Wanted",
    CurrentValue = State.SilentAim.TargetNotWanted,
    Flag = "SA_TargetNotWanted",
    Callback = function(v) State.SilentAim.TargetNotWanted = v end
})
TabSilent:CreateToggle({
    Name = "Target Police Teams",
    CurrentValue = State.SilentAim.TargetPoliceTeams,
    Flag = "SA_TargetPolice",
    Callback = function(v) State.SilentAim.TargetPoliceTeams = v end
})
TabSilent:CreateToggle({
    Name = "Require Visible (Raycast)",
    CurrentValue = State.SilentAim.RequireVisible,
    Flag = "SA_Visible",
    Callback = function(v) State.SilentAim.RequireVisible = v end
})

TabSilent:CreateSection("Hitbox Expander")
TabSilent:CreateToggle({
    Name = "Enable Hitbox Expander",
    CurrentValue = State.Hitbox.Enabled,
    Flag = "HB_Enabled",
    Callback = function(v)
        State.Hitbox.Enabled = v
        updateHitboxes()
    end
})
TabSilent:CreateSlider({
    Name = "Hitbox Size Multiplier",
    Range = {1, 5},
    Increment = 0.1,
    Suffix = "x",
    CurrentValue = State.Hitbox.SizeMultiplier,
    Flag = "HB_Size",
    Callback = function(v)
        State.Hitbox.SizeMultiplier = v
        updateHitboxes()
    end
})
TabSilent:CreateToggle({
    Name = "Expand Body (HRP/Torso)",
    CurrentValue = State.Hitbox.ExpandBody,
    Flag = "HB_Body",
    Callback = function(v)
        State.Hitbox.ExpandBody = v
        updateHitboxes()
    end
})
TabSilent:CreateToggle({
    Name = "Expand Head",
    CurrentValue = State.Hitbox.ExpandHead,
    Flag = "HB_Head",
    Callback = function(v)
        State.Hitbox.ExpandHead = v
        updateHitboxes()
    end
})
TabSilent:CreateSlider({
    Name = "Hitbox Transparency",
    Range = {0, 1},
    Increment = 0.05,
    Suffix = "",
    CurrentValue = State.Hitbox.Transparency,
    Flag = "HB_Transparency",
    Callback = function(v)
        State.Hitbox.Transparency = v
        updateHitboxes()
    end
})

-- Rage Tab
TabRage:CreateSection("Movement / Desync")
TabRage:CreateToggle({
    Name = "Bhop (auto jump while walking)",
    CurrentValue = State.Rage.Bhop,
    Flag = "Rage_Bhop",
    Callback = function(v) setBhop(v) end
})
TabRage:CreateToggle({
    Name = "Anti-Aim (spin character, not camera)",
    CurrentValue = State.Rage.AntiAim,
    Flag = "Rage_AntiAim",
    Callback = function(v) setAntiAim(v) end
})
TabRage:CreateDropdown({
    Name = "Anti-Aim Mode",
    Options = {"Spin", "Jitter"},
    CurrentOption = {State.Rage.AntiAimMode},
    MultipleOptions = false,
    Flag = "Rage_AntiAimMode",
    Callback = function(opt)
        local v = (typeof(opt) == "table" and opt[1]) or opt
        State.Rage.AntiAimMode = v or "Spin"
    end
})
TabRage:CreateSlider({
    Name = "Anti-Aim Spin Speed",
    Range = {1, 60},
    Increment = 1,
    Suffix = "",
    CurrentValue = State.Rage.AntiAimSpeed,
    Flag = "Rage_AntiAimSpeed",
    Callback = function(v) State.Rage.AntiAimSpeed = v end
})

TabRage:CreateSection("Combat")
TabRage:CreateToggle({
    Name = "No Recoil",
    CurrentValue = State.Rage.NoRecoil,
    Flag = "Rage_NoRecoil",
    Callback = function(v)
        State.Rage.NoRecoil = v
        State.GunMods.NoRecoil = v
        Rayfield:Notify({
            Title = "Vesper Hub",
            Content = v and "No recoil enabled." or "No recoil disabled.",
            Duration = 2
        })
    end
})

-- Gun Mods Tab
TabGunMods:CreateSection("Weapon Mods")
TabGunMods:CreateToggle({
    Name = "No Spread",
    CurrentValue = State.GunMods.NoSpread,
    Flag = "GM_NoSpread",
    Callback = function(v)
        State.GunMods.NoSpread = v
        task.spawn(patchWeaponContainers)
        task.spawn(function() pcall(patchGunTables, true) end)
    end
})
TabGunMods:CreateToggle({
    Name = "No Recoil",
    CurrentValue = State.GunMods.NoRecoil,
    Flag = "GM_NoRecoil",
    Callback = function(v)
        State.GunMods.NoRecoil = v
        State.Rage.NoRecoil = v
        task.spawn(patchWeaponContainers)
        task.spawn(function() pcall(patchGunTables, true) end)
    end
})
TabGunMods:CreateToggle({
    Name = "Infinite Ammo",
    CurrentValue = State.GunMods.InfiniteAmmo,
    Flag = "GM_InfAmmo",
    Callback = function(v)
        State.GunMods.InfiniteAmmo = v
        task.spawn(patchWeaponContainers)
        task.spawn(function() pcall(patchGunTables, true) end)
    end
})
TabGunMods:CreateToggle({
    Name = "Rapid Fire",
    CurrentValue = State.GunMods.RapidFire,
    Flag = "GM_RapidFire",
    Callback = function(v)
        State.GunMods.RapidFire = v
        task.spawn(patchWeaponContainers)
        task.spawn(function() pcall(patchGunTables, true) end)
    end
})
TabGunMods:CreateSlider({
    Name = "Rapid Fire Shots (per shot)",
    Range = {1, 120},
    Increment = 1,
    Suffix = " shots",
    CurrentValue = State.GunMods.RapidFireShots,
    Flag = "GM_RapidFireShots",
    Callback = function(v)
        State.GunMods.RapidFireShots = math.clamp(math.floor(tonumber(v) or 1), 1, 120)
    end
})

TabGunMods:CreateParagraph({
    Title = "Note",
    Content = "No spread / no recoil / infinite ammo use metatable hooks + live stat patching (values/attributes/GC tables). Rapid fire duplicates weapon FireServer calls (1-120). If a game uses a fully custom gun module, tell me the game name and I’ll hard-patch that system."
})

-- Chams Tab
TabChams:CreateSection("Personal / Player Chams")
TabChams:CreateToggle({
    Name = "Enable Chams",
    CurrentValue = State.Chams.Enabled,
    Flag = "CH_Enabled",
    Callback = function(v)
        State.Chams.Enabled = v
        if not v then
            clearAllChams()
        else
            refreshAllChams()
        end
    end
})

TabChams:CreateToggle({
    Name = "Body Chams",
    CurrentValue = State.Chams.BodyEnabled,
    Flag = "CH_BodyEnabled",
    Callback = function(v)
        State.Chams.BodyEnabled = v
        refreshAllChams()
    end
})
TabChams:CreateDropdown({
    Name = "Body Material",
    Options = {"ForceField", "Neon"},
    CurrentOption = {State.Chams.BodyMaterial},
    MultipleOptions = false,
    Flag = "CH_BodyMaterial",
    Callback = function(opt)
        State.Chams.BodyMaterial = (typeof(opt) == "table" and opt[1]) or opt or "ForceField"
        refreshAllChams()
    end
})
TabChams:CreateColorPicker({
    Name = "Body Color",
    Color = State.Chams.BodyColor,
    Flag = "CH_BodyColor",
    Callback = function(c)
        State.Chams.BodyColor = c
        refreshAllChams()
    end
})
TabChams:CreateSlider({
    Name = "Body Transparency",
    Range = {0, 1},
    Increment = 0.05,
    Suffix = "",
    CurrentValue = State.Chams.BodyTransparency,
    Flag = "CH_BodyTrans",
    Callback = function(v)
        State.Chams.BodyTransparency = v
        refreshAllChams()
    end
})

TabChams:CreateSection("Weapon Chams")
TabChams:CreateToggle({
    Name = "Weapon Chams",
    CurrentValue = State.Chams.WeaponEnabled,
    Flag = "CH_WeaponEnabled",
    Callback = function(v)
        State.Chams.WeaponEnabled = v
        refreshAllChams()
    end
})
TabChams:CreateDropdown({
    Name = "Weapon Material",
    Options = {"ForceField", "Neon"},
    CurrentOption = {State.Chams.WeaponMaterial},
    MultipleOptions = false,
    Flag = "CH_WeaponMaterial",
    Callback = function(opt)
        State.Chams.WeaponMaterial = (typeof(opt) == "table" and opt[1]) or opt or "ForceField"
        refreshAllChams()
    end
})
TabChams:CreateColorPicker({
    Name = "Weapon Color",
    Color = State.Chams.WeaponColor,
    Flag = "CH_WeaponColor",
    Callback = function(c)
        State.Chams.WeaponColor = c
        refreshAllChams()
    end
})
TabChams:CreateSlider({
    Name = "Weapon Transparency",
    Range = {0, 1},
    Increment = 0.05,
    Suffix = "",
    CurrentValue = State.Chams.WeaponTransparency,
    Flag = "CH_WeaponTrans",
    Callback = function(v)
        State.Chams.WeaponTransparency = v
        refreshAllChams()
    end
})

-- Misc Tab
TabMisc:CreateSection("Xray")
TabMisc:CreateToggle({
    Name = "Enable Xray",
    CurrentValue = State.Misc.XrayEnabled,
    Flag = "M_Xray",
    Callback = function(v)
        setXray(v)
    end
})
TabMisc:CreateSlider({
    Name = "Xray Transparency",
    Range = {0, 1},
    Increment = 0.05,
    Suffix = " (0=off, 1=full)",
    CurrentValue = State.Misc.XrayTransparency,
    Flag = "M_XrayT",
    Callback = function(v)
        State.Misc.XrayTransparency = v
        updateXrayTransparency()
    end
})

TabMisc:CreateSection("Hit Sound Effects")
TabMisc:CreateToggle({
    Name = "Enable Custom Hit Sounds",
    CurrentValue = State.Misc.HitSoundEnabled,
    Flag = "M_HitSoundEnabled",
    Callback = function(v)
        State.Misc.HitSoundEnabled = v
        if v then ensureHitSound() end
    end
})
TabMisc:CreateDropdown({
    Name = "Hit Sound Preset",
    Options = {"Rust Headshot", "Rust Body", "Normal", "Minecraft Bow Crit", "TF2 Crit", "Other", "Retro", "Custom"},
    CurrentOption = {State.Misc.HitSoundMode},
    MultipleOptions = false,
    Flag = "M_HitSoundMode",
    Callback = function(opt)
        local v = (typeof(opt) == "table" and opt[1]) or opt
        State.Misc.HitSoundMode = v or "Rust Headshot"
        ensureHitSound()
    end
})
TabMisc:CreateInput({
    Name = "Custom Sound ID (numbers or rbxassetid://...)",
    PlaceholderText = "e.g. 1234567890",
    RemoveTextAfterFocusLost = false,
    Callback = function(text)
        State.Misc.CustomHitSoundId = text or ""
        ensureHitSound()
    end
})
TabMisc:CreateButton({
    Name = "Test Hit Sound",
    Callback = function()
        local prev = State.Misc.HitSoundEnabled
        State.Misc.HitSoundEnabled = true
        ensureHitSound()
        playHitSound()
        State.Misc.HitSoundEnabled = prev
    end
})

TabMisc:CreateSection("Community / Utility")
TabMisc:CreateButton({
    Name = "Vesper hub",
    Callback = function()
        local link = "https://discord.gg/xA3yfVAJZh"
        local copied = false
        if setclipboard then
            local ok = pcall(function() setclipboard(link) end)
            copied = ok == true
        elseif toclipboard then
            local ok = pcall(function() toclipboard(link) end)
            copied = ok == true
        end
        Rayfield:Notify({
            Title = "Vesper Hub",
            Content = copied and ("Discord invite copied:\n" .. link) or ("Invite link:\n" .. link),
            Duration = 6
        })
    end
})

TabMisc:CreateButton({
    Name = "Unload Cheat",
    Callback = function()
        local ok, err = pcall(function()
            if HUB.Unload then
                HUB.Unload()
            end
        end)
        if not ok then
            warn("[Vesper Hub] Unload error:", err)
            pcall(function()
                Rayfield:Notify({
                    Title = "Vesper Hub",
                    Content = "Unload hit an error (check console).",
                    Duration = 4
                })
            end)
        end
    end
})

--// Main loops
local function getPlayerBoxData(plr)
    local char = plr.Character
    if not char then return nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local head = char:FindFirstChild("Head")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not (hrp and head and hum) then return nil end

    local minX, minY = math.huge, math.huge
    local maxX, maxY = -math.huge, -math.huge
    local onScreenAny = false

    local points = {
        head.Position + Vector3.new(0, 0.6, 0),
        head.Position + Vector3.new(0, -0.6, 0),
        hrp.Position + Vector3.new(1.5, 2.2, 0),
        hrp.Position + Vector3.new(-1.5, 2.2, 0),
        hrp.Position + Vector3.new(1.5, -2.8, 0),
        hrp.Position + Vector3.new(-1.5, -2.8, 0),
    }

    for _, p in ipairs(points) do
        local v2, on = worldToViewport(p)
        if on then
            onScreenAny = true
            minX = math.min(minX, v2.X)
            minY = math.min(minY, v2.Y)
            maxX = math.max(maxX, v2.X)
            maxY = math.max(maxY, v2.Y)
        end
    end

    if not onScreenAny then return nil end

    local boxPos = Vector2.new(minX, minY)
    local boxSize = Vector2.new(math.max(1, maxX - minX), math.max(1, maxY - minY))
    return {
        Char = char,
        HRP = hrp,
        Head = head,
        Hum = hum,
        Pos = boxPos,
        Size = boxSize,
        Top = Vector2.new((minX + maxX) / 2, minY),
        Bottom = Vector2.new((minX + maxX) / 2, maxY),
    }
end

local function updatePlayerESP()
    if not Drawing then return end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local obj = HUB.Drawings[plr]
            if not obj then
                createPlayerESP(plr)
                obj = HUB.Drawings[plr]
            end

            if not obj then
                continue
            end

            local show, resolvedTeamName = shouldShowPlayer(plr)
            if not show then
                hidePlayerESP(obj)
                continue
            end

            local data = getPlayerBoxData(plr)
            local hrp = getHRP(plr)
            local localHrp = getHRP(LocalPlayer)
            if not (data and hrp and localHrp) then
                hidePlayerESP(obj)
                continue
            end

            local dist = (hrp.Position - localHrp.Position).Magnitude
            if dist > (tonumber(State.ESP.MaxDistance) or 2500) then
                hidePlayerESP(obj)
                continue
            end

            local color = teamColor(plr)
            local wanted = isWanted(plr)
            local teamName = resolvedTeamName or getTeamName(plr)
            local displayName = plr.DisplayName or plr.Name
            local hp = math.floor(data.Hum.Health + 0.5)
            local maxHp = math.max(1, math.floor(data.Hum.MaxHealth + 0.5))

            obj.BoxOutline.Visible = true
            obj.BoxOutline.Position = data.Pos
            obj.BoxOutline.Size = data.Size

            obj.Box.Visible = true
            obj.Box.Position = data.Pos
            obj.Box.Size = data.Size
            obj.Box.Color = color

            obj.Name.Visible = State.ESP.Names == true
            if obj.Name.Visible then
                local tag = wanted and " [WANTED]" or ""
                obj.Name.Text = string.format("%s (%s)%s", tostring(displayName), tostring(teamName), tag)
                obj.Name.Position = Vector2.new(data.Top.X, data.Top.Y - 14)
                obj.Name.Color = wanted and Color3.fromRGB(255, 90, 90) or color
            end

            obj.Distance.Visible = State.ESP.Distance == true
            if obj.Distance.Visible then
                obj.Distance.Text = string.format("[%dm]", math.floor(dist))
                obj.Distance.Position = Vector2.new(data.Bottom.X, data.Bottom.Y + 2)
                obj.Distance.Color = Color3.fromRGB(220, 220, 220)
            end

            local hpFrac = math.clamp(hp / maxHp, 0, 1)
            local barHeight = data.Size.Y
            local barWidth = 2
            local barX = data.Pos.X - 6
            local barY = data.Pos.Y

            obj.HealthBarOutline.Visible = State.ESP.Health == true
            obj.HealthBarFill.Visible = State.ESP.Health == true
            if obj.HealthBarOutline.Visible then
                obj.HealthBarOutline.Position = Vector2.new(barX - 1, barY - 1)
                obj.HealthBarOutline.Size = Vector2.new(barWidth + 2, barHeight + 2)

                obj.HealthBarFill.Size = Vector2.new(barWidth, math.max(1, barHeight * hpFrac))
                obj.HealthBarFill.Position = Vector2.new(barX, barY + (barHeight - obj.HealthBarFill.Size.Y))
                obj.HealthBarFill.Color = Color3.fromHSV((hpFrac * 0.33), 1, 1)
            end

            obj.Health.Visible = State.ESP.Health == true
            if obj.Health.Visible then
                obj.Health.Text = tostring(hp)
                obj.Health.Position = Vector2.new(barX - 10, barY + (barHeight - (obj.HealthBarFill.Size.Y or barHeight)) - 2)
                obj.Health.Color = Color3.fromRGB(255,255,255)
            end

            obj.Tracer.Visible = false
        end
    end

    for plr, _ in pairs(HUB.Drawings) do
        if not plr or not plr.Parent then
            removePlayerESP(plr)
        end
    end
end

local specialScanAccumulator = 0
local specialObjectsCache = {}

local function refreshSpecialObjectsCache()
    table.clear(specialObjectsCache)
    if not (State.SpecialESP.Cameras or State.SpecialESP.Safes or State.SpecialESP.MoneyPrinters) then
        return
    end

    for _, inst in ipairs(Workspace:GetDescendants()) do
        local category, color = getSpecialCategory(inst)
        if category then
            specialObjectsCache[#specialObjectsCache + 1] = {inst = inst, category = category, color = color}
        end
    end
end

local function updateSpecialESP()
    if not Drawing then return end
    if not (State.SpecialESP.Cameras or State.SpecialESP.Safes or State.SpecialESP.MoneyPrinters) then
        for _, d in pairs(HUB.SpecialDrawings) do
            pcall(function() d.Visible = false end)
        end
        return
    end

    local camPos = Camera.CFrame.Position
    local seen = {}

    for _, entry in ipairs(specialObjectsCache) do
        local inst = entry.inst
        if inst and inst.Parent and inst:IsDescendantOf(Workspace) then
            local pos = getInstancePosition(inst)
            if pos then
                local dist = (pos - camPos).Magnitude
                if dist <= (tonumber(State.SpecialESP.MaxDistance) or 3000) then
                    local v2, onScreen = worldToViewport(pos)
                    local d = getSpecialText(inst)
                    if d then
                        seen[inst] = true
                        if onScreen then
                            d.Visible = true
                            d.Position = Vector2.new(v2.X, v2.Y)
                            d.Color = entry.color
                            d.Text = string.format("%s [%dm]", entry.category, math.floor(dist))
                        else
                            d.Visible = false
                        end
                    end
                else
                    local d = HUB.SpecialDrawings[inst]
                    if d then d.Visible = false end
                end
            else
                local d = HUB.SpecialDrawings[inst]
                if d then d.Visible = false end
            end
        else
            removeSpecialDrawing(inst)
        end
    end

    for inst, d in pairs(HUB.SpecialDrawings) do
        if not seen[inst] then
            pcall(function() d.Visible = false end)
            if not (inst and inst.Parent) then
                removeSpecialDrawing(inst)
            end
        end
    end
end

--// Connections / setup
setupHooks()

for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= LocalPlayer then
        createPlayerESP(plr)
        bindHumanoidHitWatcher(plr)
    end
end

addConn(Players.PlayerAdded:Connect(function(plr)
    if plr ~= LocalPlayer then
        createPlayerESP(plr)
        bindHumanoidHitWatcher(plr)
        task.defer(function()
            if State.Chams.Enabled then
                applyChamsToPlayer(plr)
            end
        end)
    end
end))

addConn(Players.PlayerRemoving:Connect(function(plr)
    removePlayerESP(plr)
end))

addConn(Workspace.DescendantAdded:Connect(function(inst)
    if HUB._unloaded then return end
    if State.Misc.XrayEnabled and inst:IsA("BasePart") then
        applyXrayToPart(inst)
    end
    if (State.SpecialESP.Cameras or State.SpecialESP.Safes or State.SpecialESP.MoneyPrinters) and (inst:IsA("Model") or inst:IsA("BasePart")) then
        local cat = getSpecialCategory(inst)
        if cat then
            specialScanAccumulator = 999
        end
    end
end))

addConn(RunService.RenderStepped:Connect(function(dt)
    if HUB._unloaded then return end
    if Camera ~= Workspace.CurrentCamera then
        Camera = Workspace.CurrentCamera
    end

    -- silent aim target cache (computed once per frame, hooks read the cache)
    if State.SilentAim.Enabled then
        refreshSilentAimTarget()
    else
        HUB.SilentAimTarget = nil
    end

    if State.ESP.Enabled then
        updatePlayerESP()
    else
        for _, obj in pairs(HUB.Drawings) do
            hidePlayerESP(obj)
        end
    end

    specialScanAccumulator += dt
    if specialScanAccumulator >= 2 then
        specialScanAccumulator = 0
        refreshSpecialObjectsCache()
    end
    updateSpecialESP()
end))

-- periodic maintenance (hitboxes/chams/gunmods/xray)
task.spawn(function()
    while not HUB._unloaded do
        if State.Hitbox.Enabled then
            pcall(updateHitboxes)
        end
        if State.Chams.Enabled then
            pcall(refreshAllChams)
        end
        if State.Misc.XrayEnabled then
            pcall(updateXrayTransparency)
        end
        if State.GunMods.NoRecoil or State.Rage.NoRecoil or State.GunMods.NoSpread or State.GunMods.InfiniteAmmo or State.GunMods.RapidFire then
            pcall(patchWeaponContainers)
            -- don't rescan GC every loop (expensive); scan occasionally, patch cached tables every loop
            pcall(patchGunTables, false)
        end
        task.wait(2)
    end
end)

-- Character respawn handling
addConn(LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    if HUB._unloaded then return end
    if State.Rage.AntiAim then
        setAntiAim(true)
    end
    if State.Rage.Bhop then
        setBhop(true)
    end
    if State.Misc.XrayEnabled then
        setXray(true)
    end
    if State.GunMods.NoRecoil or State.Rage.NoRecoil or State.GunMods.NoSpread or State.GunMods.InfiniteAmmo or State.GunMods.RapidFire then
        task.delay(0.5, patchWeaponContainers)
        task.delay(1, function() pcall(patchGunTables, true) end)
    end
end))

-- Keep gun patching responsive when tools are equipped
addConn(LocalPlayer.CharacterAdded:Connect(function(char)
    addConn(char.ChildAdded:Connect(function(child)
        if HUB._unloaded then return end
        if child:IsA("Tool") then
            task.delay(0.1, patchWeaponContainers)
            task.delay(0.25, function() pcall(patchGunTables, false) end)
        end
    end))
end))
if LocalPlayer.Character then
    addConn(LocalPlayer.Character.ChildAdded:Connect(function(child)
        if HUB._unloaded then return end
        if child:IsA("Tool") then
            task.delay(0.1, patchWeaponContainers)
            task.delay(0.25, function() pcall(patchGunTables, false) end)
        end
    end))
end

addConn(LocalPlayer.Backpack.ChildAdded:Connect(function(child)
    if HUB._unloaded then return end
    if child:IsA("Tool") then
        task.delay(0.1, patchWeaponContainers)
    end
end))

-- Initial state (everything starts OFF; no loops/features auto-enabled)
refreshSpecialObjectsCache()
clearSpecialESP()
cleanupAllPlayerESP()
restoreAllHitboxes()
restoreXray()
clearAllChams()

--// Unload
function HUB.Unload()
    if HUB._unloaded then return end
    HUB._unloaded = true

    -- disable features
    State.ESP.Enabled = false
    State.SpecialESP.Cameras = false
    State.SpecialESP.Safes = false
    State.SpecialESP.MoneyPrinters = false
    State.SilentAim.Enabled = false
    State.SilentAim.TargetWanted = false
    State.SilentAim.TargetNotWanted = false
    State.SilentAim.TargetPoliceTeams = false
    State.Hitbox.Enabled = false
    State.Rage.Bhop = false
    State.Rage.AntiAim = false
    State.Rage.NoRecoil = false
    State.GunMods.NoSpread = false
    State.GunMods.NoRecoil = false
    State.GunMods.InfiniteAmmo = false
    State.GunMods.RapidFire = false
    State.Misc.HitSoundEnabled = false
    State.Misc.XrayEnabled = false
    State.Chams.Enabled = false
    State.Chams.BodyEnabled = false
    State.Chams.WeaponEnabled = false

    pcall(function() setBhop(false) end)
    pcall(function() setAntiAim(false) end)
    pcall(function() restoreAllHitboxes() end)
    pcall(function() restoreXray() end)
    pcall(function() clearAllChams() end)
    pcall(function() cleanupAllPlayerESP() end)
    pcall(function() clearSpecialESP() end)

    -- restore hooks/metatables
    if HUB.Originals.RestoreHooks then pcall(HUB.Originals.RestoreHooks) end
    if HUB.Originals.RestoreNamecall then pcall(HUB.Originals.RestoreNamecall) end
    if HUB.Originals.RestoreGunMods then pcall(HUB.Originals.RestoreGunMods) end
    if HUB.Originals.RestoreHitSoundHook then pcall(HUB.Originals.RestoreHitSoundHook) end

    -- restore autorotate
    pcall(function()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and HUB.Desync.OriginalAutoRotate ~= nil then
            hum.AutoRotate = HUB.Desync.OriginalAutoRotate
        end
    end)

    disconnectAll()

    if hitSoundTemplate then pcall(function() hitSoundTemplate:Destroy() end) end
    if hitSoundFolder then pcall(function() hitSoundFolder:Destroy() end) end
    hitSoundTemplate = nil
    hitSoundFolder = nil

    pcall(function()
        if Rayfield and Rayfield.Destroy then
            Rayfield:Destroy()
        end
    end)

    -- final fallback notify if UI still exists
    pcall(function()
        if Rayfield and Rayfield.Notify then
            Rayfield:Notify({
                Title = "Vesper Hub",
                Content = "Unloaded.",
                Duration = 3
            })
        end
    end)
end

Rayfield:Notify({
    Title = "Vesper Hub",
    Content = "Loaded (all features OFF). Team detection fixed. Gun mods use hooks + live patching. Unload is ready.",
    Duration = 5
})

