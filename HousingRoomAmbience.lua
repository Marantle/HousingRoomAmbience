local ADDON, HRA = ...

HRA.VERSION = "0.14.1"

local DEFAULT_SETTINGS = {
    muteAll = false,
    shuffle = false,
    stripHidden = false,
    mySongs = true,
    -- nothing goes out or comes in until the player turns one on
    shareGroup = false,
    shareGuild = false,
}

function HRA.Print(fmt, ...)
    print("|cffFFD700Room Ambience|r " .. string.format(fmt, ...))
end

local events = CreateFrame("Frame")
HRA.events = events
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("CURRENT_HOUSE_INFO_RECIEVED")
events:RegisterEvent("HOUSE_PLOT_ENTERED")
events:RegisterEvent("HOUSE_PLOT_EXITED")
events:RegisterEvent("CHAT_MSG_ADDON")

events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then
            return
        end
        HousingRoomAmbienceDB = HousingRoomAmbienceDB or {}
        local db = HousingRoomAmbienceDB
        db.houses = db.houses or {}
        db.blocked = db.blocked or {}
        db.settings = db.settings or {}
        db.settings.minimap = db.settings.minimap or {}
        for k, v in pairs(DEFAULT_SETTINGS) do
            if db.settings[k] == nil then
                db.settings[k] = v
            end
        end
        HRA.LoadMySongs()
        HRA.UpdateSaved()
        HRA.RegisterPrefix()
        HRA.ApplyStripPos()
        HRA.ApplyMinimapButton()
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        -- Every addon has loaded by the first of these. Rooms keep syncing in
        -- quiet mode so a groupmate without Chamberlain still gets them.
        local isLogin, isReload = ...
        if event == "PLAYER_ENTERING_WORLD" and (isLogin or isReload) then
            HRA.quiet = C_AddOns.IsAddOnLoaded("Chamberlain")
            if HRA.quiet then
                HRA.Print(HRA.L["QUIET_NOTICE"])
            end
        end
        HRA.CheckHouse()
    elseif event == "HOUSE_PLOT_ENTERED" or event == "HOUSE_PLOT_EXITED" then
        HRA.CheckHouse()
    elseif event == "CURRENT_HOUSE_INFO_RECIEVED" then
        HRA.OnHouseInfo(...)
    elseif event == "GROUP_ROSTER_UPDATE" then
        HRA.OnRosterUpdate()
    elseif event == "HOUSING_LAYOUT_ROOM_SELECTION_CHANGED" or event == "HOUSING_LAYOUT_ROOM_REMOVED" then
        HRA.OnLayoutEvent(event, ...)
    elseif event == "CHAT_MSG_ADDON" then
        HRA.OnAddonMessage(...)
    end
end)

SLASH_ROOMAMBIENCE1 = "/roomambience"
SLASH_ROOMAMBIENCE2 = "/ramb"
SlashCmdList["ROOMAMBIENCE"] = function(msg)
    msg = msg:lower():match("^%s*(.-)%s*$")
    if msg == "" then
        HRA.ToggleRoomWindow()
    elseif msg == "strip" then
        HRA.ToggleStrip()
    elseif msg == "mute" then
        HRA.ToggleMuteAll()
        HRA.Print(HRA.L[HousingRoomAmbienceDB.settings.muteAll and "SLASH_MUTED" or "SLASH_UNMUTED"])
    elseif msg == "settings" then
        HRA.ToggleSettings()
    elseif msg == "version" then
        HRA.Print("%s", HRA.VERSION)
    else
        HRA.Print(HRA.L["SLASH_HELP"])
    end
end
