local _, HRA = ...

-- One search window for both lists. It sits on a screen-wide invisible button
-- so a click anywhere outside closes it. Clicking a row plays it over the room
-- and closing hands the room's sounds back. For music the window stays open
-- after Add, since a playlist is usually built a few tracks at a time.

local ROW_H = 18
local MAX_ROWS = 200

local catcher = CreateFrame("Button", "HousingRoomAmbiencePicker", UIParent)
catcher:SetAllPoints(UIParent)
catcher:SetFrameStrata("FULLSCREEN_DIALOG")
catcher:RegisterForClicks("AnyUp")
catcher:Hide()
table.insert(UISpecialFrames, "HousingRoomAmbiencePicker")

local win = CreateFrame("Frame", nil, catcher, "BackdropTemplate")
win:SetSize(440, 460)
win:SetPoint("CENTER")
win:EnableMouse(true) -- or clicks on the window would reach the catcher
HRA.SkinWindow(win, "PICK_TITLE_MUSIC")

local kind -- "music" or "ambience"
local onPick -- gets the picked id, answers false once nothing more fits
local selected
local results = {}

local searchBox = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
searchBox:SetSize(404, 20)
searchBox:SetPoint("TOPLEFT", 20, -36)
searchBox:SetAutoFocus(false)
searchBox:SetMaxLetters(60)

local searchHint = searchBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
searchHint:SetPoint("LEFT", 6, 0)

local status = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
status:SetPoint("TOPLEFT", 16, -64)
status:SetPoint("RIGHT", -16, 0)
status:SetJustifyH("LEFT")
status:SetWordWrap(false)
status:SetTextColor(HRA.RGBA(HRA.COLORS.muted, 1))

local scroll, list = HRA.MakeScrollList(win)
scroll:SetPoint("TOPLEFT", 12, -82)
scroll:SetPoint("BOTTOMRIGHT", -30, 42)
list:SetWidth(396)

local btnUse = HRA.MakeButton(win, "", 130, 22)
btnUse:SetPoint("BOTTOMLEFT", 12, 10)
local btnClose = HRA.MakeButton(win, "CLOSE", 70, 22)
btnClose:SetPoint("BOTTOMRIGHT", -12, 10)

local Render

local rows = HRA.MakeRowPool(list, ROW_H, function(row)
    row:SetScript("OnClick", function(self)
        selected = self.id
        HRA.Preview(selected, kind)
        Render()
    end)
end)

local function RenderRow(i, entry)
    local row = rows.Get(i)
    row.id = entry.id
    row.text:SetText(entry.text)
    -- a row without an id is a header
    row:EnableMouse(entry.id ~= nil)
    if not entry.id then
        row.text:SetTextColor(HRA.RGBA(HRA.COLORS.muted, 1))
    elseif entry.id == selected then
        row.text:SetTextColor(HRA.RGBA(HRA.COLORS.tipGold, 1))
    else
        row.text:SetTextColor(1, 1, 1)
    end
end

function Render()
    for i, entry in ipairs(results) do
        RenderRow(i, entry)
    end
    rows.Finish(#results)
    btnUse:SetEnabled(selected ~= nil and not btnUse.full)
end

local function Add(id, text)
    results[#results + 1] = { id = id, text = text }
end

-- Every sound of this kind the house already plays somewhere, so the track
-- from the hall is one click away for the next room.
local function ListInHouse()
    local h = HRA.GetHouse(HRA.house)
    if not h then
        return
    end
    local seen = {}
    local function Each(e)
        local ids = kind == "music" and e.music or { e.ambience }
        for _, id in ipairs(ids or {}) do
            -- a muted room's silence shows as the switch in the room window, so skip it
            if not seen[id] and id ~= HRA.SILENCE then
                if not next(seen) then
                    Add(nil, HRA.L["PICK_IN_HOUSE"])
                end
                seen[id] = true
                Add(id, "   " .. HRA.SoundName(id))
            end
        end
    end
    if h.default then
        Each(h.default)
    end
    for _, e in pairs(h.rooms) do
        Each(e)
    end
end

local function Matches(text, words)
    for _, word in ipairs(words) do
        if not text:find(word, 1, true) then
            return false
        end
    end
    return true
end

local function Search(text)
    wipe(results)
    local words = {}
    for word in text:lower():gmatch("%S+") do
        words[#words + 1] = word
    end
    if #words == 0 then
        ListInHouse()
        if kind == "ambience" then
            Add(nil, HRA.L["PICK_QUICK"])
            for _, pick in ipairs(HRA.QUICK_AMBIENCE) do
                Add(pick.id, "   " .. HRA.L[pick.key])
            end
        end
        status:SetText(HRA.L[kind == "music" and "PICK_EMPTY_MUSIC" or "PICK_EMPTY_AMBIENCE"])
    else
        local source = kind == "music" and HRA.MUSIC_LIST or HRA.AMBIENCE_LIST
        for id, path in source:gmatch("(%d+);([^\n]+)") do
            if Matches(path, words) then
                Add(tonumber(id), path)
                if #results == MAX_ROWS then
                    break
                end
            end
        end
        status:SetText(string.format(HRA.L[#results == MAX_ROWS and "PICK_FIRST_X" or "PICK_FOUND_X"], #results))
    end
    scroll:SetVerticalScroll(0)
    Render()
end

local function Close()
    catcher:Hide()
end

searchBox:SetScript("OnTextChanged", function(self)
    searchHint:SetShown(self:GetText() == "")
    Search(self:GetText())
end)
searchBox:SetScript("OnEscapePressed", Close)
searchBox:SetScript("OnEnterPressed", searchBox.ClearFocus)

catcher:SetScript("OnClick", Close)
catcher:SetScript("OnHide", function()
    searchBox:ClearFocus()
    HRA.Preview(nil)
end)
btnClose:SetScript("OnClick", Close)

btnUse:SetScript("OnClick", function()
    local more = onPick(selected)
    if kind ~= "music" then
        Close()
        return
    end
    btnUse.full = more == false
    status:SetText(string.format(HRA.L[btnUse.full and "PICK_ADDED_FULL_X" or "PICK_ADDED_X"], HRA.SoundName(selected)))
    Render()
end)

-- forKind is "music" or "ambience". done(id) runs on each pick, and for music
-- answers false once the playlist is full.
function HRA.OpenPicker(forKind, done, full)
    kind = forKind
    onPick = done
    selected = nil
    btnUse.full = full
    win.title:SetText(HRA.L[kind == "music" and "PICK_TITLE_MUSIC" or "PICK_TITLE_AMBIENCE"])
    btnUse:SetText(HRA.L[kind == "music" and "PICK_ADD" or "PICK_USE"])
    searchHint:SetText(HRA.L[kind == "music" and "PICK_HINT_MUSIC" or "PICK_HINT_AMBIENCE"])
    catcher:Show()
    -- SetText only fires OnTextChanged on a change, so search by hand
    searchBox:SetText("")
    Search("")
    searchBox:SetFocus()
end
