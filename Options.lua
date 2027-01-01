-- The settings page under Options > AddOns.
local _, ns = ...

local function header(layout, text)
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
end

local function register(category, db, key, label)
    local default = ns.DEFAULTS[key]
    return Settings.RegisterAddOnSetting(category, "VANISHINGACT_" .. key, key, db,
        type(default), label, default)
end

local function checkbox(category, db, key, label, tooltip)
    Settings.CreateCheckbox(category, register(category, db, key, label), tooltip)
end

local function slider(category, db, key, label, min, max, step, unit, tooltip)
    local options = Settings.CreateSliderOptions(min, max, step)
    if MinimalSliderWithSteppersMixin then
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            -- round away floating point noise, such as 0.15000000001
            return (math.floor(value * 100 + 0.5) / 100) .. " " .. unit
        end)
    end
    Settings.CreateSlider(category, register(category, db, key, label), options, tooltip)
end

local function modeChoices()
    local container = Settings.CreateControlTextContainer()
    for value, mode in ipairs(ns.MODES) do
        container:Add(value, mode.name)
    end
    return container:GetData()
end

function ns.BuildOptions(db)
    local category, layout = Settings.RegisterVerticalLayoutCategory("Vanishing Act")

    checkbox(category, db, "enabled", "Enable Vanishing Act", "Same as typing /vact.")

    header(layout, "When each part shows")
    for _, group in ipairs(ns.GROUPS) do
        Settings.CreateDropdown(category, register(category, db, "mode_" .. group.key, group.name),
            modeChoices, "Mousing over it shows it in every mode.")
    end

    header(layout, "Timing")
    slider(category, db, "fadeOut", "Fade out time", 0, 10, 0.5, "sec",
        "How long things take to disappear.")
    slider(category, db, "fadeIn", "Fade in time", 0, 1, 0.05, "sec",
        "How long things take to appear.")
    slider(category, db, "combatLinger", "Stay after combat", 0, 15, 1, "sec",
        "How long to wait after a fight before fading.")
    slider(category, db, "hoverPad", "Mouseover reach", 0, 40, 2, "px",
        "How close the mouse must be to reveal something.")

    header(layout, "Minimap")
    checkbox(category, db, "questMinimap", "Show minimap near quests",
        "Show the minimap when a quest objective, turn-in or new quest is in its range.")

    header(layout, "Player frame")
    slider(category, db, "lowHealth", "Stay visible below health", 0, 100, 5, "%",
        "Keeps your player frame up while your health is under this. 0 turns it off.")

    header(layout, "Chat")
    checkbox(category, db, "chatMessages", "Show chat for new messages",
        "Turn off to show chat only by the mode above, mouseover or while typing.")
    checkbox(category, db, "publicChat", "Include public channels", "General, Trade and so on.")
    checkbox(category, db, "emotes", "Include emotes")
    slider(category, db, "chatLinger", "Chat stays for", 3, 60, 1, "sec",
        "How long chat stays after a message.")

    Settings.RegisterAddOnCategory(category)
    ns.category = category
end
