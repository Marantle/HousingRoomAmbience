std = "lua51"
max_line_length = false

-- Globals the addon writes to
globals = {
    "CM",
    "ChamberlainMinstrelDB",
    "SLASH_CM1",
    "SlashCmdList",
}

-- WoW API globals we read but never assign to
read_globals = {
    -- Namespaced APIs
    "C_Timer",
    "C_Spell",
    "C_ChatInfo",
    "Settings",
    -- Frame creation
    "CreateFrame",
    "UIParent",
    "GameTooltip",
    -- Font templates
    "GameFontNormal",
    "GameFontNormalSmall",
    -- Unit
    "UnitName",
    "UnitGUID",
    "UnitExists",
    "UnitIsUnit",
    -- Group
    "IsInGroup",
    "IsInRaid",
    "GetRaidRosterInfo",
    "LE_PARTY_CATEGORY_INSTANCE",
    -- Combat / encounter
    "IsEncounterInProgress",
    "InCombatLockdown",
    -- Misc
    "GetTime",
    "RAID_CLASS_COLORS",
    "CLASS_SORT_ORDER",
    "Minimap",
    "GetCursorPosition",
}
