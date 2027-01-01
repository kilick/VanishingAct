package.path = "tests/?.lua;" .. package.path
local wow = require("wow")

local FRAMES = {
    "MainActionBar", "MultiBarBottomLeft", "MultiBarRight", "MultiBarLeft",
    "DamageMeter", "PlayerFrame", "TargetFrame", "MinimapCluster", "BagsBar",
    "ChatFrame1", "ChatFrame1EditBox", "GeneralDockManager",
    "MultiCastActionBarFrame", "Minimap",
    "MicroMenuContainer",
}

local passed, failed = 0, 0
local realPrint = print

local function test(name, fn)
    wow.load(".", "VanishingAct", FRAMES)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1
    else failed = failed + 1; realPrint("FAIL " .. name .. ": " .. tostring(err)) end
end

local function visible(name) assert(_G[name].alpha == 1, name .. " should be visible, alpha " .. _G[name].alpha) end
local function hidden(name) assert(_G[name].alpha == 0, name .. " should be hidden, alpha " .. _G[name].alpha) end

local function all(check, names)
    for _, name in ipairs(names) do check(name) end
end

local COMBAT = { "MainActionBar", "MultiBarBottomLeft", "MultiBarRight", "MultiBarLeft",
                 "DamageMeter", "PlayerFrame", "TargetFrame", "MinimapCluster",
                 "MultiCastActionBarFrame" }

test("out of combat nothing shows, moving or not, even with a target", function()
    wow.target = true; wow.run(4)
    all(hidden, COMBAT); hidden("BagsBar"); hidden("ChatFrame1"); hidden("ChatFrame1EditBox")
    wow.moving = true; wow.run(4); all(hidden, COMBAT)
end)

test("combat shows everything, including bags and chat", function()
    wow.run(4); wow.combat = true; wow.run(1)
    all(visible, COMBAT); visible("BagsBar"); visible("ChatFrame1")
end)

test("fades softly after combat, following a short linger", function()
    wow.combat = true; wow.run(1); wow.combat = false
    wow.run(3); all(visible, COMBAT)
    wow.run(2.5)
    local a = MainActionBar.alpha
    assert(a > 0 and a < 1, "expected mid-fade, got " .. a)
    wow.run(4); all(hidden, COMBAT)
end)

test("hovering reveals only that group", function()
    wow.run(4); MultiBarRight.hovered = true; wow.run(1)
    visible("MultiBarRight"); visible("MultiBarLeft"); hidden("MainActionBar")
    MultiBarRight.hovered = false; wow.run(4)
    hidden("MultiBarRight"); hidden("MultiBarLeft")
end)

test("a frame the game has hidden can't be hovered", function()
    MultiBarRight.shown, MultiBarRight.hovered = false, true
    wow.run(4); hidden("MultiBarLeft")
end)

test("a chat message shows chat for a while", function()
    wow.run(4); wow.fire("CHAT_MSG_WHISPER"); wow.run(1); visible("ChatFrame1")
    wow.run(14); hidden("ChatFrame1")
end)

test("public channels and emotes bring up chat too", function()
    for _, event in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE" }) do
        wow.run(14); hidden("ChatFrame1")
        wow.fire(event); wow.run(1); visible("ChatFrame1")
    end
end)

test("any line added to a chat window brings chat up", function()
    wow.run(14); hidden("ChatFrame1")
    ChatFrame1:AddMessage("You receive loot", 1, 1, 1, 1)
    wow.run(1); visible("ChatFrame1")
end)

test("ignored kinds and hidden chat windows don't bring chat up", function()
    VanishingActDB.publicChat, VanishingActDB.emotes = false, false
    wow.run(14)
    ChatFrame1:AddMessage("trade", 1, 1, 1, 2)
    ChatFrame1:AddMessage("waves", 1, 1, 1, 3)
    wow.run(1); hidden("ChatFrame1")
    ChatFrame1:Hide()
    ChatFrame1:AddMessage("unseen", 1, 1, 1, 1)
    ChatFrame1:Show(); wow.run(1); hidden("ChatFrame1")
end)

test("below 75% health the player frame stays up, and nothing else", function()
    wow.health = 0.5; wow.run(30)
    visible("PlayerFrame"); hidden("MainActionBar")
    wow.health = 0.8; wow.run(1); hidden("PlayerFrame")
    wow.health = 0.75; wow.run(1); hidden("PlayerFrame")
    wow.health = 0.74; wow.run(1); visible("PlayerFrame")
    VanishingActDB.lowHealth = 0; wow.run(4); hidden("PlayerFrame")
end)

test("typing keeps chat visible", function()
    wow.focus = ChatFrame1EditBox; wow.run(20); visible("ChatFrame1")
end)

test("dragging a spell shows bars even while running", function()
    wow.cursor = "spell"; wow.run(4)
    visible("MainActionBar"); visible("MultiBarRight"); hidden("MinimapCluster")
end)

test("edit mode shows everything", function()
    wow.newFrame("EditModeManagerFrame"); wow.run(4)
    visible("MultiBarRight"); visible("DamageMeter"); visible("BagsBar")
end)

test("/vact turns off, restores everything and is remembered", function()
    wow.run(4)
    SlashCmdList.VANISHINGACT(""); visible("MainActionBar"); visible("BagsBar")
    wow.run(4); visible("MainActionBar")
    assert(VanishingActDB.enabled == false)
    SlashCmdList.VANISHINGACT(""); wow.run(4); hidden("MainActionBar")
    assert(VanishingActDB.enabled == true)
end)

test("/vact status and /vact what print without errors", function()
    SlashCmdList.VANISHINGACT("status")
    assert(table.concat(wow.printed, "\n"):find("not found"))
    wow.mouseFoci = { MainActionBar }
    SlashCmdList.VANISHINGACT("what")
    assert(wow.printed[#wow.printed]:find("MainActionBar"))
    wow.mouseFoci = {}
    SlashCmdList.VANISHINGACT("what")
    assert(wow.printed[#wow.printed]:find("nothing"))
end)

test("minimap is hidden once faded, and returns on hover, combat or /vact", function()
    wow.run(1); assert(Minimap.shown, "still shown while fading")
    wow.run(4); assert(not Minimap.shown)
    MinimapCluster.hovered = true; wow.run(1); assert(Minimap.shown)
    MinimapCluster.hovered = false; wow.run(4); assert(not Minimap.shown)
    wow.combat = true; wow.run(1); assert(Minimap.shown)
    wow.combat = false; wow.run(8); assert(not Minimap.shown)
    SlashCmdList.VANISHINGACT(""); assert(Minimap.shown)
end)

test("a minimap the player hid stays hidden", function()
    Minimap.shown = false; wow.combat = true; wow.run(1)
    assert(not Minimap.shown)
end)

test("in a party or raid nothing is hidden, and it hides again after leaving", function()
    wow.run(4); wow.grouped = true; wow.run(1)
    all(visible, COMBAT); visible("BagsBar"); visible("ChatFrame1"); assert(Minimap.shown)
    wow.run(30); all(visible, COMBAT)
    wow.grouped = false; wow.run(4)
    all(hidden, COMBAT); hidden("BagsBar"); assert(not Minimap.shown)
end)

test("resting in town keeps the minimap up, and nothing else", function()
    wow.run(4); assert(not Minimap.shown)
    wow.resting = true; wow.run(30)
    visible("MinimapCluster"); assert(Minimap.shown)
    hidden("MainActionBar"); hidden("BagsBar"); hidden("ChatFrame1")
    wow.resting = false; wow.run(4)
    hidden("MinimapCluster"); assert(not Minimap.shown)
end)

local function db() return VanishingActDB end
local function printed() return table.concat(wow.printed, "\n") end

test("a town counts as town without resting; open country doesn't", function()
    wow.subzone = "Lakeshire"; wow.run(30)
    assert(_G.MinimapCluster:GetAlpha() == 1, "minimap hidden in town")
    wow.subzone = "Stonewatch Falls"; wow.run(4)
    assert(_G.MinimapCluster:GetAlpha() == 0, "minimap shown outside town")
end)

test("the options page registers without errors", function()
    assert(not printed():find("failed to load"), printed())
    assert(wow.registered, "category not added to the AddOns list")
    for key in pairs(db()) do assert(wow.settings[key], "no control for " .. key) end
end)

test("/vact options opens the page, but not in combat", function()
    wow.inLockdown = true; SlashCmdList.VANISHINGACT("options")
    assert(not wow.openedCategory)
    wow.inLockdown = false; SlashCmdList.VANISHINGACT("options")
    assert(wow.openedCategory == 42)
end)

test("each mode shows what it says", function()
    local expect = { -- combat, group, town
        { true, true, false }, { true, true, true }, { true, false, false },
        { false, false, false }, { true, true, true },
    }
    for mode, shows in ipairs(expect) do
        for i, state in ipairs({ "combat", "grouped", "resting" }) do
            db().mode_rightBars = mode
            wow.combat, wow.grouped, wow.resting = false, false, false
            wow.run(12); wow[state] = true; wow.run(1)
            local want = shows[i] and 1 or 0
            assert(MultiBarRight.alpha == want, "mode " .. mode .. " " .. state)
        end
    end
end)

test("'always show' hands the frame back to the game", function()
    wow.run(4); db().mode_minimap = 5; wow.run(1)
    visible("MinimapCluster"); assert(Minimap.shown)
    MinimapCluster.alpha = 0.5; wow.run(1)
    assert(MinimapCluster.alpha == 0.5, "still overriding the game")
    db().mode_minimap = 1; wow.run(4); hidden("MinimapCluster")
end)

test("unticking Enable shows everything", function()
    wow.run(4); db().enabled = false; wow.run(1)
    visible("MainActionBar"); assert(Minimap.shown)
    db().enabled = true; wow.run(4); hidden("MainActionBar")
end)

test("the timing sliders are used, including zero", function()
    db().fadeOut, db().combatLinger = 0, 0
    wow.run(0.1); hidden("MainActionBar")
    db().fadeIn = 0; wow.combat = true; wow.run(0.1); visible("MainActionBar")
    wow.combat = false; wow.run(0.1); hidden("MainActionBar")
end)

test("chat options choose which messages count", function()
    db().publicChat, db().emotes = false, false
    wow.run(4)
    wow.fire("CHAT_MSG_CHANNEL"); wow.fire("CHAT_MSG_EMOTE"); wow.run(1); hidden("ChatFrame1")
    wow.fire("CHAT_MSG_SAY"); wow.run(1); visible("ChatFrame1")
    db().chatMessages = false; wow.run(20)
    wow.fire("CHAT_MSG_SAY"); wow.run(1); hidden("ChatFrame1")
end)

test("saved settings load, 'off' from 0.1 carries over, bad values reset", function()
    wow.saved = { disabled = true, mode_buffs = 99, fadeOut = "soon", mode_bags = 5 }
    wow.load(".", "VanishingAct", FRAMES)
    assert(db().enabled == false and db().disabled == nil)
    assert(db().mode_buffs == 1 and db().fadeOut == 3 and db().mode_bags == 5)
end)

test("minimap shows when a quest marker comes into range", function()
    wow.quests = { { questID = 7, x = 0.8, y = 0.5 } } -- 300 yards away
    wow.run(4); hidden("MinimapCluster")
    wow.playerX = 0.75; wow.run(1) -- 50 yards
    visible("MinimapCluster"); assert(Minimap.shown); hidden("MainActionBar")
    wow.playerX = 0.5; wow.run(5); hidden("MinimapCluster")
end)

test("a new quest nearby or standing in a quest area shows it too", function()
    wow.run(4); wow.questLines = { { x = 0.55, y = 0.5 } }; wow.run(1)
    visible("MinimapCluster")
    wow.questLines = { { x = 0.55, y = 0.5, isHidden = true } }; wow.run(5)
    hidden("MinimapCluster")
    wow.quests, wow.blob = { { questID = 7, x = 0.9, y = 0.5 } }, 7; wow.run(1)
    visible("MinimapCluster")
end)

test("quest option off, or no player position, leaves the minimap hidden", function()
    wow.quests = { { questID = 7, x = 0.5, y = 0.5 } }
    db().questMinimap = false; wow.run(4); hidden("MinimapCluster")
    db().questMinimap, wow.playerX = true, nil; wow.run(4); hidden("MinimapCluster")
end)

test("a failing quest API doesn't break the addon", function()
    C_QuestLog.GetQuestsOnMap = function() error("nope") end
    wow.run(4); hidden("MinimapCluster"); hidden("MainActionBar")
    SlashCmdList.VANISHINGACT("quests")
    assert(printed():find("couldn't read"))
end)

test("/vact quests reports what it sees", function()
    wow.quests = { { questID = 7, x = 0.8, y = 0.5 } }
    SlashCmdList.VANISHINGACT("quests")
    assert(printed():find("1 quest objectives") and printed():find("nearest 300"), printed())
end)

realPrint(passed .. " passed, " .. failed .. " failed")
os.exit(failed == 0 and 0 or 1)
