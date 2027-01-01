-- A tiny fake of the parts of the WoW API that addons here use.
-- Run tests with LuaJIT, which is Lua 5.1 like the game.
local wow = {}

local Frame = {}
Frame.__index = Frame
function Frame:SetScript(kind, fn) self.scripts[kind] = fn end
function Frame:RegisterEvent(event)
    if wow.unknownEvents[event] then error("unknown event " .. event) end
    self.events[event] = true
end
function Frame:SetAlpha(a)
    assert(type(a) == "number" and a >= 0 and a <= 1, "bad alpha " .. tostring(a))
    self.alpha = a
end
function Frame:AddMessage() end
function Frame:GetAlpha() return self.alpha end
function Frame:IsVisible() return self.shown end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:IsMouseOver() return self.hovered end
function Frame:GetName() return self.name end
function Frame:GetParent() return self.parent end

local function newFrame(name)
    local f = setmetatable({ name = name, alpha = 1, shown = true, hovered = false,
                             scripts = {}, events = {} }, Frame)
    if name then _G[name] = f end
    return f
end

-- Mirrors the argument order of Blizzard's Settings functions on Forever.
function wow.fakeSettings()
    local category = { GetID = function() return 42 end }
    local layout = { AddInitializer = function() end }
    local function check(setting, kind)
        assert(setting and setting.kind == kind, "wrong setting type for a " .. kind .. " control")
    end
    return {
        RegisterVerticalLayoutCategory = function() return category, layout end,
        RegisterAddOnCategory = function(c) assert(c == category); wow.registered = c end,
        RegisterAddOnSetting = function(c, variable, key, tbl, kind, name, default)
            assert(c == category and type(variable) == "string" and type(name) == "string")
            assert(type(default) == kind and type(tbl[key]) == kind, "bad setting " .. key)
            assert(not wow.settings[key], "registered twice: " .. key)
            wow.settings[key] = { kind = kind, name = name }
            return wow.settings[key]
        end,
        CreateCheckbox = function(_, setting) check(setting, "boolean") end,
        CreateSlider = function(_, setting, options)
            check(setting, "number"); assert(options.max > options.min)
        end,
        CreateSliderOptions = function(min, max, step)
            return { min = min, max = max, step = step,
                     SetLabelFormatter = function(_, _, fn) assert(fn(min)) end }
        end,
        CreateDropdown = function(_, setting, options)
            check(setting, "number"); assert(#options() > 1)
        end,
        CreateControlTextContainer = function()
            local data = {}
            return { Add = function(_, v, label) data[#data + 1] = { v, label } end,
                     GetData = function() return data end }
        end,
        OpenToCategory = function(id) wow.openedCategory = id end,
    }
end

-- Starts a fresh game: resets state, creates the named frames, loads the addon.
function wow.load(addonDir, addonName, frameNames)
    wow.now, wow.moving, wow.combat, wow.target, wow.taxi = 1000, false, false, false, false
    wow.grouped, wow.resting, wow.subzone = false, false, ""
    wow.cursor, wow.focus, wow.mouseFoci = nil, nil, {}
    wow.unknownEvents, wow.printed, wow.frames = {}, {}, {}

    _G.print = function(msg) table.insert(wow.printed, msg) end
    _G.GetTime = function() return wow.now end
    _G.IsPlayerMoving = function() return wow.moving end
    _G.UnitAffectingCombat = function() return wow.combat end
    _G.IsInGroup = function() return wow.grouped end
    _G.IsResting = function() return wow.resting end
    wow.health = 1
    _G.Enum = { LuaCurveType = { Step = 1 } }
    _G.CreateColor = function(r, g, b, a) return { GetRGBA = function() return r, g, b, a end } end
    _G.C_CurveUtil = { CreateColorCurve = function()
        local points = {}
        return { points = points, SetType = function() end,
                 ClearPoints = function() for i = #points, 1, -1 do points[i] = nil end end,
                 AddPoint = function(_, x, y) points[#points + 1] = { x, y } end }
    end }
    -- a step curve: the last point at or below the health
    _G.UnitHealthPercent = function(_, _, curve)
        local value
        for _, point in ipairs(curve.points) do
            if wow.health >= point[1] then value = point[2] end
        end
        return value
    end
    _G.hooksecurefunc = function(object, method, hook)
        local original = object[method]
        object[method] = function(...) original(...); hook(...) end
    end
    _G.ChatTypeInfo = { SYSTEM = { id = 1 }, CHANNEL1 = { id = 2 }, EMOTE = { id = 3 } }
    _G.NUM_CHAT_WINDOWS = 10
    _G.GetSubZoneText = function() return wow.subzone end
    _G.UnitExists = function() return wow.target end
    _G.UnitOnTaxi = function() return wow.taxi end
    _G.GetCursorInfo = function() if wow.cursor then return wow.cursor end end
    _G.GetCurrentKeyBoardFocus = function() return wow.focus end
    _G.GetMouseFoci = function() return wow.mouseFoci end
    _G.SlashCmdList = {}
    _G.UIParent, _G.WorldFrame = {}, {}
    _G.VanishingActDB, _G.EditModeManagerFrame = wow.saved, nil
    wow.saved = nil
    wow.inLockdown, wow.settings, wow.openedCategory = false, {}, nil
    _G.InCombatLockdown = function() return wow.inLockdown end
    _G.CreateSettingsListSectionHeaderInitializer = function(name) return { header = name } end
    _G.MinimalSliderWithSteppersMixin = { Label = { Right = 2 } }
    _G.Settings = wow.fakeSettings()
    -- a 1000 by 1000 yard zone with the player in the middle
    wow.quests, wow.questLines, wow.blob, wow.playerX = {}, {}, nil, 0.5
    _G.C_Map = {
        GetBestMapForUnit = function() return 1 end,
        GetPlayerMapPosition = function()
            if wow.playerX then return { GetXY = function() return wow.playerX, 0.5 end } end
        end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }
    _G.C_Minimap = {
        GetViewRadius = function() return 100 end,
        IsInsideQuestBlob = function(id) return id == wow.blob end,
    }
    _G.C_QuestLog = { GetQuestsOnMap = function() return wow.quests end }
    _G.C_QuestLine = {
        RequestQuestLinesForMap = function() end,
        GetAvailableQuestLines = function() return wow.questLines end,
    }
    _G.CreateFrame = function()
        local f = newFrame()
        table.insert(wow.frames, f)
        return f
    end
    for _, name in ipairs(frameNames) do
        _G[name] = nil
        newFrame(name)
    end

    -- load the files the .toc lists, sharing one private table, like the game
    local ns = {}
    for line in io.lines(addonDir .. "/" .. addonName .. ".toc") do
        if line:match("%.lua%s*$") then
            assert(loadfile(addonDir .. "/" .. line:match("^%s*(.-)%s*$")))(addonName, ns)
        end
    end
    wow.fire("ADDON_LOADED", addonName)
end

function wow.fire(event, ...)
    for _, f in ipairs(wow.frames) do
        if f.events[event] then f.scripts.OnEvent(f, event, ...) end
    end
end

-- Advance the game by some seconds, at 60 frames a second.
function wow.run(seconds)
    for _ = 1, math.ceil(seconds * 60) do
        wow.now = wow.now + 1 / 60
        for _, f in ipairs(wow.frames) do
            if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 1 / 60) end
        end
    end
end

wow.newFrame = newFrame
return wow
