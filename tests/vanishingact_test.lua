package.path = "tests/?.lua;" .. package.path
local wow = require("wow")

local FRAMES = {
    "MainActionBar", "MultiBarBottomLeft", "MultiBarRight", "MultiBarLeft",
    "DamageMeter", "PlayerFrame", "TargetFrame", "MinimapCluster", "BagsBar",
    "ChatFrame1", "ChatFrame1EditBox", "GeneralDockManager",
    "MultiCastActionBarFrame", "Minimap",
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
    assert(VanishingActDB.disabled == true)
    SlashCmdList.VANISHINGACT(""); wow.run(4); hidden("MainActionBar")
    assert(VanishingActDB.disabled == false)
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

realPrint(passed .. " passed, " .. failed .. " failed")
os.exit(failed == 0 and 0 or 1)
