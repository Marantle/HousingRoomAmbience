local _, HRA = ...

local W, PAD, ROW_H = 400, 14, 22
local INNER = W - 2 * PAD

local win = CreateFrame("Frame", "HousingRoomAmbienceSettings", UIParent, "BackdropTemplate")
win:SetSize(W, 582)
win:SetFrameStrata("DIALOG")
win:SetClampedToScreen(true)
win:Hide()
table.insert(UISpecialFrames, "HousingRoomAmbienceSettings")
HRA.SkinWindow(win, "SET_TITLE")
HRA.AddCloseButton(win)
local ApplyPos = HRA.MakeMovable(win, "settingsPos")

local refreshers = {}
local y = 36

-- A switch bound to settings[key], its name and a line of help on the left
-- and an On/Off button on the right. onChange runs after a flip.
local function SwitchRow(labelKey, hintKey, key, onChange)
    local label = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", PAD, -y)
    label:SetText(HRA.L[labelKey])
    local hint = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -3)
    hint:SetWidth(INNER - 80)
    hint:SetJustifyH("LEFT")
    hint:SetText(HRA.L[hintKey])
    hint:SetTextColor(HRA.RGBA(HRA.COLORS.muted, 1))

    local b = HRA.MakeButton(win, "", 60, 22)
    b:SetPoint("TOPRIGHT", -PAD, -y)
    local function Refresh()
        local on = HousingRoomAmbienceDB.settings[key]
        b:SetText(HRA.L[on and "SET_ON" or "SET_OFF"])
        HRA.SetButtonActive(b, on)
    end
    b:SetScript("OnClick", function()
        local s = HousingRoomAmbienceDB.settings
        s[key] = not s[key]
        Refresh()
        if onChange then
            onChange()
        end
    end)
    refreshers[#refreshers + 1] = Refresh

    y = y + 22 + hint:GetStringHeight() + 14
    local rule = HRA.MakeRule(win)
    rule:SetPoint("TOPLEFT", PAD, -(y - 8))
    rule:SetPoint("RIGHT", -PAD, 0)
end

SwitchRow("SET_SHARE_GROUP", "SET_HINT_SHARE_GROUP", "shareGroup", HRA.ShareChanged)
SwitchRow("SET_SHARE_GUILD", "SET_HINT_SHARE_GUILD", "shareGuild", HRA.ShareChanged)
SwitchRow("SET_MUTE_ALL", "SET_HINT_MUTE_ALL", "muteAll", HRA.Refresh)
SwitchRow("SET_MY_SONGS", "SET_HINT_MY_SONGS", "mySongs", HRA.Refresh)
SwitchRow("SET_HIDE_STRIP", "SET_HINT_HIDE_STRIP", "stripHidden", HRA.RefreshStrip)
SwitchRow("SET_HIDE_MINIMAP", "SET_HINT_HIDE_MINIMAP", "minimapHidden", HRA.ApplyMinimapButton)

local head = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
head:SetPoint("TOPLEFT", PAD, -(y + 4))
head:SetText(HRA.L["SET_BLOCKED"])
local rule = HRA.MakeRule(win)
rule:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -3)
rule:SetPoint("RIGHT", -PAD, 0)

local empty = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
empty:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -12)
empty:SetWidth(INNER)
empty:SetJustifyH("LEFT")
empty:SetText(HRA.L["SET_NO_BLOCKED"])
empty:SetTextColor(HRA.RGBA(HRA.COLORS.muted, 1))

local scroll, list = HRA.MakeScrollList(win)
scroll:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -8)
scroll:SetPoint("BOTTOMRIGHT", -30, PAD)
list:SetWidth(INNER - 16)

local rows = HRA.MakeRowPool(list, ROW_H + 4, function(row)
    row.text:SetPoint("RIGHT", -80, 0)
    row.unblock = HRA.MakeButton(row, "SET_UNBLOCK", 70, ROW_H)
    row.unblock:SetPoint("RIGHT")
    row.unblock:SetScript("OnClick", function(self)
        HRA.UnblockHouse(self:GetParent().key)
        HRA.RefreshSettings()
    end)
end)

function HRA.RefreshSettings()
    if not win:IsShown() then
        return
    end
    for _, refresh in ipairs(refreshers) do
        refresh()
    end
    local keys = {}
    for key in pairs(HousingRoomAmbienceDB.blocked) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    for i, key in ipairs(keys) do
        local row = rows.Get(i)
        local owner = HousingRoomAmbienceDB.blocked[key]
        row.key = key
        row.text:SetText(owner == true and HRA.L["SET_UNKNOWN_OWNER"] or string.format(HRA.L["STRIP_HOUSE_X"], owner))
    end
    rows.Finish(#keys)
    empty:SetShown(#keys == 0)
end

win:SetScript("OnShow", HRA.RefreshSettings)

function HRA.ToggleSettings()
    if win:IsShown() then
        win:Hide()
        return
    end
    ApplyPos(360, 60)
    win:Show()
end
