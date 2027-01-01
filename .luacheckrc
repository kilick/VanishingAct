std = "lua51"
max_line_length = 100
exclude_files = { "tests" }

globals = { "VanishingActDB", "SlashCmdList", "SLASH_VANISHINGACT1" }

read_globals = {
    "CreateFrame", "GetTime", "UnitAffectingCombat", "IsInGroup", "IsResting", "GetSubZoneText",
    "C_CurveUtil", "CreateColor", "Enum", "UnitHealthPercent",
    "hooksecurefunc", "ChatTypeInfo", "NUM_CHAT_WINDOWS",
    "GetCursorInfo", "GetCurrentKeyBoardFocus", "GetMouseFoci",
    "UIParent", "WorldFrame", "EditModeManagerFrame", "Minimap",
    "InCombatLockdown", "Settings", "CreateSettingsListSectionHeaderInitializer",
    "MinimalSliderWithSteppersMixin",
    "C_Map", "C_Minimap", "C_QuestLog", "C_QuestLine",
}
