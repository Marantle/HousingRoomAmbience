local ADDON, HRA = ...

-- The minimap button, through LibDBIcon so button collector addons can
-- gather it like any other. Left click shows or hides the strip, right click
-- opens the sounds window.

local broker = LibStub("LibDataBroker-1.1"):NewDataObject(ADDON, {
    type = "launcher",
    icon = "Interface\\AddOns\\HousingRoomAmbience\\Media\\Logo.png",
    OnClick = function(_, button)
        if button == "RightButton" then
            HRA.ToggleRoomWindow()
        else
            HRA.ToggleStrip()
        end
    end,
    OnTooltipShow = function(tt)
        tt:AddLine(HRA.L["WIN_TITLE"], HRA.RGBA(HRA.COLORS.tipGold, 1))
        tt:AddLine(HRA.L["MM_TT_LEFT"], 0.8, 0.8, 0.8)
        tt:AddLine(HRA.L["MM_TT_RIGHT"], 0.8, 0.8, 0.8)
    end,
})

local registered = false

-- On load and from the settings switch. The library keeps the button's spot
-- in settings.minimap and reads hide from it, but its own Hide and Show don't
-- write it, so that happens here.
function HRA.ApplyMinimapButton()
    local s = HousingRoomAmbienceDB.settings
    local icon = LibStub("LibDBIcon-1.0")
    s.minimap.hide = s.minimapHidden or nil
    if not registered then
        icon:Register(ADDON, broker, s.minimap)
        registered = true
    elseif s.minimapHidden then
        icon:Hide(ADDON)
    else
        icon:Show(ADDON)
    end
end
