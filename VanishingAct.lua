-- Vanishing Act: softly fade out any UI you aren't using.
-- Only alpha is ever changed (never Show/Hide), so it is safe in combat.

local addonName, ns = ...

-- A group fades as one: hovering any frame in it reveals all of them.
-- "key" names the group's saved setting, so don't change it once released.
-- Frame names that don't exist are skipped (see /vact status).
local GROUPS = {
    { key = "bottomBars", name = "Bottom bars", bars = true, frames = {
        "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight",
        "StanceBar", "PetActionBar" } },
    { key = "rightBars", name = "Right bars", bars = true, frames = {
        "MultiBarRight", "MultiBarLeft" } },
    { key = "extraBars", name = "Extra bars", bars = true, frames = {
        "MultiBar5", "MultiBar6", "MultiBar7" } },
    { key = "totems", name = "Totems", bars = true, frames = {
        "MultiCastActionBarFrame", "TotemFrame" } },
    { key = "damageMeter", name = "Damage meter", frames = {
        "DamageMeter", "DamageMeterSessionWindow1",
        "DamageMeterSessionWindow2", "DamageMeterSessionWindow3" } },
    { key = "cooldowns", name = "Cooldowns", frames = {
        "EssentialCooldownViewer", "UtilityCooldownViewer",
        "BuffIconCooldownViewer", "BuffBarCooldownViewer" } },
    { key = "playerFrame", name = "Player frame", frames = { "PlayerFrame", "PetFrame" } },
    { key = "targetFrame", name = "Target frame", frames = { "TargetFrame", "FocusFrame" } },
    { key = "groupFrames", name = "Group frames", frames = {
        "PartyFrame", "CompactRaidFrameContainer" } },
    { key = "minimap", name = "Minimap", minimap = true, frames = {
        "MinimapCluster", "GameTimeFrame", "QueueStatusButton" } },
    { key = "questTracker", name = "Quest tracker", frames = { "ObjectiveTrackerFrame" } },
    { key = "buffs", name = "Buffs", frames = { "BuffFrame", "DebuffFrame" } },
    { key = "menu", name = "Menu buttons", frames = { "MicroMenuContainer" } },
    { key = "bags", name = "Bags", frames = { "BagsBar" } },
    { key = "xpBar", name = "XP bar", frames = {
        "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" } },
    { key = "chat", name = "Chat", chat = true, frames = {
        "ChatFrame1", "ChatFrame2", "ChatFrame3", "ChatFrame4", "ChatFrame5",
        "GeneralDockManager", "ChatFrame1ButtonFrame", "ChatFrameMenuButton",
        "ChatFrameChannelButton", "QuickJoinToastButton",
        "ChatFrame1EditBox", "ChatFrame1EditBoxPrompt" } },
}

-- Outdoor towns. The game only says you're resting inside an inn or a capital,
-- so these are matched by name (English clients).
local TOWNS = {}
for _, town in ipairs({
    "Goldshire", "Sentinel Hill", "Lakeshire", "Darkshire", "Thelsamar", "Kharanos",
    "Menethil Harbor", "Southshore", "Tarren Mill", "Brill", "The Sepulcher",
    "Refuge Pointe", "Hammerfall", "Aerie Peak", "Revantusk Village", "Booty Bay",
    "Grom'gol Base Camp", "Rebel Camp", "Kargath", "Stonard", "Nethergarde Keep",
    "Morgan's Vigil", "Flame Crest", "Thorium Point", "Chillwind Camp",
    "Light's Hope Chapel", "Razor Hill", "Sen'jin Village", "Bloodhoof Village",
    "Camp Narache", "The Crossroads", "Ratchet", "Camp Taurajo", "Dolanaar", "Auberdine",
    "Astranaar", "Splintertree Post", "Sun Rock Retreat", "Nijel's Point",
    "Shadowprey Village", "Freewind Post", "Theramore Isle", "Brackenwall Village",
    "Gadgetzan", "Feathermoon Stronghold", "Camp Mojache", "Talrendis Point", "Valormok",
    "Bloodvenom Post", "Talonbranch Glade", "Emerald Sanctuary", "Marshal's Refuge",
    "Cenarion Hold", "Everlook", "Nighthaven", "Farholde Keep", "Rog'mar",
    "Powderfuse Port",
}) do
    TOWNS[town] = true
end

-- When a group shows. Hovering the mouse shows it in every mode.
local MODES = {
    { name = "Combat and group",
      show = function(st) return st.combat or st.grouped end },
    { name = "Combat, group and town",
      show = function(st) return st.combat or st.grouped or st.town end },
    { name = "Combat only", show = function(st) return st.combat end },
    { name = "Mouseover only", show = function() return false end },
    { name = "Always show", show = function() return true end, release = true },
}

local DEFAULTS = {
    enabled = true,
    fadeIn = 0.2,       -- seconds to fade in
    fadeOut = 3,        -- seconds to fade out
    combatLinger = 4,   -- seconds combat UI stays after a fight
    chatLinger = 10,    -- seconds chat stays after a message
    hoverPad = 8,       -- extra pixels around a frame that count as hovering
    chatMessages = true,
    publicChat = true,  -- General, Trade and other channels
    emotes = true,
    questMinimap = true, -- show the minimap when quest markers are near
    lowHealth = 75,     -- keep the player frame up below this % of health (0 is off)
}
for _, group in ipairs(GROUPS) do
    DEFAULTS["mode_" .. group.key] = group.minimap and 2 or 1
end

ns.GROUPS, ns.MODES, ns.DEFAULTS = GROUPS, MODES, DEFAULTS

-- replaced by the saved settings once they load
local db = {}
for key, value in pairs(DEFAULTS) do db[key] = value end

local combatEndedAt, chatAt = -100, -100

local function loadSettings()
    VanishingActDB = VanishingActDB or {}
    db = VanishingActDB
    -- version 0.1 saved "disabled" instead of "enabled"
    if db.disabled ~= nil then
        db.enabled = not db.disabled
        db.disabled = nil
    end
    for key, value in pairs(DEFAULTS) do
        if type(db[key]) ~= type(value) then db[key] = value end
    end
    for _, group in ipairs(GROUPS) do
        local key = "mode_" .. group.key
        if not MODES[db[key]] then db[key] = DEFAULTS[key] end
    end
end

local function say(msg)
    print("|cff88ccffVanishing Act:|r " .. msg)
end

local function isTyping()
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    local name = focus and focus.GetName and focus:GetName()
    return name ~= nil and name:match("^ChatFrame%d+EditBox$") ~= nil
end

-- The game doesn't tell addons what is drawn on the minimap, so compare where
-- quest markers are on the zone map with where the player is standing.
-- Returns whether one is in range, plus details for /vact quests.
local requestedMap
local function scanQuests()
    local info = { objectives = 0, available = 0 }
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return false, info end
    info.map = map

    local markers = {}
    for _, quest in ipairs(C_QuestLog.GetQuestsOnMap(map) or {}) do
        info.objectives = info.objectives + 1
        -- standing inside a quest's shaded area
        if C_Minimap.IsInsideQuestBlob(quest.questID) then info.inside = true end
        table.insert(markers, quest)
    end
    if C_QuestLine then
        if requestedMap ~= map then
            requestedMap = map
            C_QuestLine.RequestQuestLinesForMap(map)
        end
        for _, line in ipairs(C_QuestLine.GetAvailableQuestLines(map) or {}) do
            if not (line.isHidden or line.inProgress) then
                info.available = info.available + 1
                table.insert(markers, line)
            end
        end
    end

    local position = C_Map.GetPlayerMapPosition(map, "player")
    if position then
        local px, py = position:GetXY()
        local width, height = C_Map.GetMapWorldSize(map) -- in yards
        info.radius = C_Minimap.GetViewRadius()
        for _, marker in ipairs(markers) do
            local dx, dy = (marker.x - px) * width, (marker.y - py) * height
            local distance = math.sqrt(dx * dx + dy * dy)
            info.nearest = math.min(distance, info.nearest or distance)
        end
    end
    local near = info.nearest ~= nil and info.nearest <= info.radius
    return info.inside or near, info
end

local questNear, questCheckedAt = false, -100
local function isQuestNear(now)
    if not db.questMinimap then return false end
    if now - questCheckedAt >= 0.5 then
        questCheckedAt = now
        -- these can fail, for instance where the game hides your position
        local ok, near = pcall(scanQuests)
        questNear = ok and near or false
    end
    return questNear
end

local function readState(now)
    local combat = UnitAffectingCombat("player") and true or false
    if combat then combatEndedAt = now end

    return {
        quest = isQuestNear(now),
        combat = combat or (now - combatEndedAt) < db.combatLinger,
        -- in an inn, a capital or a town
        town = (IsResting() or TOWNS[GetSubZoneText()]) and true or false,
        grouped = IsInGroup() and true or false,
        chat   = isTyping() or (now - chatAt) < db.chatLinger,
        -- show everything while arranging the UI
        editing = EditModeManagerFrame and EditModeManagerFrame:IsShown(),
        -- show bars while dragging a spell or item onto them
        dragging = GetCursorInfo() ~= nil,
    }
end

local function isHovered(group)
    local pad = db.hoverPad
    for _, name in ipairs(group.frames) do
        local f = _G[name]
        if f and f:IsVisible() and f:IsMouseOver(pad, -pad, -pad, pad) then
            return true
        end
    end
    return false
end

-- Some minimap dots are drawn by the game engine and ignore fading, so the
-- map itself is also hidden once it has faded all the way out.
local hidMinimap = false
local function setMinimapShown(show)
    if not Minimap then return end
    if show and hidMinimap then
        Minimap:Show()
        hidMinimap = false
    elseif not show and Minimap:IsShown() then
        Minimap:Hide()
        hidMinimap = true
    end
end

-- The game keeps your health secret from addons, so it can't be compared here.
-- Instead the game is given a curve (opaque below the line, faded above it) and
-- picks the alpha itself; that answer can only be handed on to SetAlpha.
local healthCurve, curveLine, curveAlpha
local function setAlphaByHealth(frame, faded)
    if not healthCurve then
        healthCurve = C_CurveUtil.CreateColorCurve()
        healthCurve:SetType(Enum.LuaCurveType.Step)
    end
    local line = db.lowHealth / 100
    if line ~= curveLine or faded ~= curveAlpha then
        healthCurve:ClearPoints()
        healthCurve:AddPoint(0, CreateColor(1, 1, 1, 1))
        healthCurve:AddPoint(line, CreateColor(1, 1, 1, faded))
        curveLine, curveAlpha = line, faded
    end
    local color = UnitHealthPercent("player", false, healthCurve)
    local _, _, _, alpha = color:GetRGBA()
    frame:SetAlpha(alpha)
end

local function apply(group, alpha)
    if group.minimap then setMinimapShown(alpha > 0) end
    for _, name in ipairs(group.frames) do
        local f = _G[name]
        if f then
            local byHealth = name == "PlayerFrame" and alpha < 1 and db.lowHealth > 0
            -- if the game won't answer, fade as usual
            if not (byHealth and pcall(setAlphaByHealth, f, alpha)) then
                f:SetAlpha(alpha)
            end
        end
    end
end

-- Show a group and stop touching it, so the game is in charge of it again.
local function release(group)
    if group.released then return end
    group.released, group.alpha = true, 1
    apply(group, 1)
end

local function releaseAll()
    for _, group in ipairs(GROUPS) do release(group) end
end

local function update(group, state, elapsed)
    local mode = MODES[db["mode_" .. group.key]]
    if mode.release then return release(group) end
    group.released = false

    local show = state.editing
        or (group.bars and state.dragging)
        or mode.show(state)
        or (group.chat and state.chat)
        or (group.minimap and state.quest)
        or isHovered(group)
    local goal = show and 1 or 0
    local duration = math.max(0.001, show and db.fadeIn or db.fadeOut)
    local alpha = group.alpha or 1
    if alpha < goal then
        alpha = math.min(goal, alpha + elapsed / duration)
    elseif alpha > goal then
        alpha = math.max(goal, alpha - elapsed / duration)
    end
    group.alpha = alpha
    -- set every frame, because the game sometimes resets alpha itself
    apply(group, alpha)
end

local driver = CreateFrame("Frame")

driver:SetScript("OnUpdate", function(_, elapsed)
    if not db.enabled then return releaseAll() end
    local state = readState(GetTime())
    for _, group in ipairs(GROUPS) do
        update(group, state, elapsed)
    end
end)

local EMOTES = { CHAT_MSG_EMOTE = true, CHAT_MSG_TEXT_EMOTE = true }

local function chatCounts(event)
    if not db.chatMessages then return false end
    if event == "CHAT_MSG_CHANNEL" then return db.publicChat end
    if EMOTES[event] then return db.emotes end
    return true
end

-- Is this line one the player has chosen to ignore? Chat lines carry the id of
-- their type, which is how public channels and emotes are told apart.
local function isIgnoredLine(id)
    if not (id and ChatTypeInfo) then return false end
    for name, info in pairs(ChatTypeInfo) do
        if info.id == id then
            if name:match("^CHANNEL") then return not db.publicChat end
            if name == "EMOTE" or name == "TEXT_EMOTE" then return not db.emotes end
            return false
        end
    end
    return false
end

-- Anything printed in a chat window counts: loot, system and addon messages too.
-- A window on an unselected tab is hidden, so nothing new can be seen there.
local function watchChatWindows()
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local frame = _G["ChatFrame" .. i]
        if frame and frame.AddMessage then
            hooksecurefunc(frame, "AddMessage", function(self, _, _, _, _, id)
                if not db.chatMessages or not self:IsShown() then return end
                local ok, ignored = pcall(isIgnoredLine, id)
                if not (ok and ignored) then chatAt = GetTime() end
            end)
        end
    end
end

driver:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then return end
        loadSettings()
        watchChatWindows()
        if ns.BuildOptions then
            -- the addon still works if the options page can't be built
            local ok, err = pcall(ns.BuildOptions, db)
            if not ok then say("options page failed to load: " .. tostring(err)) end
        end
    elseif chatCounts(event) then
        chatAt = GetTime()
    end
end)

-- pcall: registering an event this client doesn't know is an error
for _, event in ipairs({
    "ADDON_LOADED",
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_CHANNEL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_RAID_WARNING",
}) do
    pcall(driver.RegisterEvent, driver, event)
end

SLASH_VANISHINGACT1 = "/vact"
SlashCmdList.VANISHINGACT = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")

    if msg == "" then
        db.enabled = not db.enabled
        if not db.enabled then releaseAll() end
        say(db.enabled and "on" or "off")
    elseif msg == "options" or msg == "config" then
        if not ns.category then
            say("the options page isn't available")
        elseif InCombatLockdown() then
            say("open the options after combat")
        else
            Settings.OpenToCategory(ns.category:GetID())
        end
    elseif msg == "status" then
        for _, group in ipairs(GROUPS) do
            local found, missing = {}, {}
            for _, name in ipairs(group.frames) do
                table.insert(_G[name] and found or missing, name)
            end
            say(group.name .. ": " .. (#found > 0 and table.concat(found, ", ") or "nothing found"))
            if #missing > 0 then
                say("   not found: " .. table.concat(missing, ", "))
            end
        end
    elseif msg == "quests" then
        local ok, near, info = pcall(scanQuests)
        if not ok then
            say("couldn't read quest locations: " .. tostring(near))
        else
            say(("map %s: %d quest objectives, %d available quests"):format(
                tostring(info.map), info.objectives, info.available))
            say(("nearest %s yd, minimap reaches %s yd, in quest area: %s, showing: %s"):format(
                info.nearest and math.floor(info.nearest) or "?",
                info.radius and math.floor(info.radius) or "?",
                info.inside and "yes" or "no", near and "yes" or "no"))
        end
    elseif msg == "what" then
        -- name whatever is under the mouse, to help add new frames
        local f = GetMouseFoci and GetMouseFoci()[1]
        local names = {}
        while f and f ~= UIParent and f ~= WorldFrame do
            table.insert(names, f:GetName() or "(unnamed)")
            f = f:GetParent()
        end
        say(#names > 0 and table.concat(names, " < ") or "nothing under the mouse")
    else
        say("/vact (on/off), /vact options, /vact status, /vact quests, /vact what")
    end
end
