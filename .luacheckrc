std = "lua51"
max_line_length = false

-- Globals the addon writes to
globals = {
    "HousingRoomAmbienceDB",
    "SLASH_ROOMAMBIENCE1",
    "SLASH_ROOMAMBIENCE2",
    "SlashCmdList",
    "UISpecialFrames",
}

-- WoW API globals we read but never assign to
read_globals = {
    -- Namespaced APIs
    "C_Timer",
    "C_AddOns",
    "C_ChatInfo",
    "C_Housing",
    "C_HousingLayout",
    "C_Sound",
    "MenuUtil",
    -- Frame creation
    "CreateFrame",
    "CreateColor",
    "UIParent",
    "LibStub",
    "GameTooltip",
    "GameTooltip_Hide",
    -- Font templates
    "GameFontNormal",
    "GameFontNormalSmall",
    "GameFontHighlightSmall",
    "GameFontDisableSmall",
    -- Sound
    "PlaySoundFile",
    "StopSound",
    "PlayMusic",
    "StopMusic",
    "GetCVar",
    "GetCVarBool",
    -- Unit and group
    "UnitName",
    "IsInGroup",
    "IsInGuild",
    "Ambiguate",
    "IsInRaid",
    "LE_PARTY_CATEGORY_INSTANCE",
    "LE_PARTY_CATEGORY_HOME",
    -- Misc
    "GetTime",
    "GetServerTime",
    "issecretvalue",
    "CopyTable",
    "tIndexOf",
    "wipe",
}
