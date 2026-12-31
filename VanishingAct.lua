-- Vanishing Act: softly fade out any UI you aren't using.
-- Only alpha is ever changed (never Show/Hide), so it is safe in combat.

local FADE_IN       = 0.20 -- seconds to fade in
local FADE_OUT      = 3.00 -- seconds to fade out
local COMBAT_LINGER = 4.0  -- combat UI stays this long after a fight
local CHAT_LINGER   = 10.0 -- chat stays this long after a new message
local HOVER_PAD     = 8    -- extra pixels around a frame that count as hovering

-- Everything shows in a party or raid, in combat or on mouseover.
-- Chat also shows for messages, and the minimap while you rest in town.
-- A group fades as one: hovering any frame in it reveals all of them.
-- Frame names that don't exist are skipped (see /vact status).
local GROUPS = {
    { name = "bottom bars", bars = true, frames = {
        "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight",
        "StanceBar", "PetActionBar" } },
    { name = "right bars", bars = true, frames = {
        "MultiBarRight", "MultiBarLeft" } },
    { name = "extra bars", bars = true, frames = {
        "MultiBar5", "MultiBar6", "MultiBar7" } },
    { name = "totems", bars = true, frames = {
        "MultiCastActionBarFrame", "TotemFrame" } },
    { name = "damage meter", frames = {
        "DamageMeter", "DamageMeterSessionWindow1",
        "DamageMeterSessionWindow2", "DamageMeterSessionWindow3" } },
    { name = "cooldowns", frames = {
        "EssentialCooldownViewer", "UtilityCooldownViewer",
        "BuffIconCooldownViewer", "BuffBarCooldownViewer" } },
    { name = "player frame", frames = { "PlayerFrame", "PetFrame" } },
    { name = "target frame", frames = { "TargetFrame", "FocusFrame" } },
    { name = "group frames", frames = {
        "PartyFrame", "CompactRaidFrameContainer" } },
    { name = "minimap", minimap = true, frames = {
        "MinimapCluster", "GameTimeFrame", "QueueStatusButton" } },
    { name = "quest tracker", frames = { "ObjectiveTrackerFrame" } },
    { name = "buffs", frames = { "BuffFrame", "DebuffFrame" } },
    { name = "menu and bags", frames = { "MicroMenuContainer", "BagsBar" } },
    { name = "xp bar", frames = {
        "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" } },
    { name = "chat", chat = true, frames = {
        "ChatFrame1", "ChatFrame2", "ChatFrame3", "ChatFrame4", "ChatFrame5",
        "GeneralDockManager", "ChatFrame1ButtonFrame", "ChatFrameMenuButton",
        "ChatFrameChannelButton", "QuickJoinToastButton",
        "ChatFrame1EditBox", "ChatFrame1EditBoxPrompt" } },
}

local enabled = true
local combatEndedAt, chatAt = -100, -100

local function say(msg)
    print("|cff88ccffVanishing Act:|r " .. msg)
end

local function isTyping()
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    local name = focus and focus.GetName and focus:GetName()
    return name ~= nil and name:match("^ChatFrame%d+EditBox$") ~= nil
end

local function readState(now)
    local combat = UnitAffectingCombat("player") and true or false
    if combat then combatEndedAt = now end

    return {
        combat = combat or (now - combatEndedAt) < COMBAT_LINGER,
        resting = IsResting() and true or false, -- in an inn or city
        grouped = IsInGroup() and true or false,
        chat   = isTyping() or (now - chatAt) < CHAT_LINGER,
        -- show everything while arranging the UI
        editing = EditModeManagerFrame and EditModeManagerFrame:IsShown(),
        -- show bars while dragging a spell or item onto them
        dragging = GetCursorInfo() ~= nil,
    }
end

local function isHovered(group)
    for _, name in ipairs(group.frames) do
        local f = _G[name]
        if f and f:IsVisible() and f:IsMouseOver(HOVER_PAD, -HOVER_PAD, -HOVER_PAD, HOVER_PAD) then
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

local function apply(group, alpha)
    if group.minimap then setMinimapShown(alpha > 0) end
    for _, name in ipairs(group.frames) do
        local f = _G[name]
        if f then f:SetAlpha(alpha) end
    end
end

local driver = CreateFrame("Frame")

driver:SetScript("OnUpdate", function(_, elapsed)
    if not enabled then return end
    local state = readState(GetTime())
    for _, group in ipairs(GROUPS) do
        local show = state.editing
            or (group.bars and state.dragging)
            or state.grouped
            or state.combat
            or (group.chat and state.chat)
            or (group.minimap and state.resting)
            or isHovered(group)
        local goal = show and 1 or 0
        local alpha = group.alpha or 1
        if alpha < goal then
            alpha = math.min(goal, alpha + elapsed / FADE_IN)
        elseif alpha > goal then
            alpha = math.max(goal, alpha - elapsed / FADE_OUT)
        end
        group.alpha = alpha
        -- set every frame, because the game sometimes resets alpha itself
        apply(group, alpha)
    end
end)

driver:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == "VanishingAct" then
            VanishingActDB = VanishingActDB or {}
            enabled = not VanishingActDB.disabled
        end
    else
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
        enabled = not enabled
        VanishingActDB = VanishingActDB or {}
        VanishingActDB.disabled = not enabled
        if not enabled then
            for _, group in ipairs(GROUPS) do
                group.alpha = 1
                apply(group, 1)
            end
        end
        say(enabled and "on" or "off")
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
        say("/vact (on/off), /vact status, /vact what")
    end
end
