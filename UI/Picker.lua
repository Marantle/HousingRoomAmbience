local _, HRA = ...

-- One search window for both lists. It sits on a screen-wide invisible button
-- so a click anywhere outside closes it. Clicking a row plays it over the room
-- and closing hands the room's sounds back. The window stays open after Add,
-- since a list is usually built a few sounds at a time.
--
-- It lists your own songs too, for either kind. A right click there edits one,
-- see UI/SongEdit.lua.

local ROW_H = 18
local MAX_ROWS = 200
local TIME_W = 32
local WIN_H = 460
local HELP_H = 620 -- tall enough for the text and the picture

local catcher = CreateFrame("Button", "HousingRoomAmbiencePicker", UIParent)
catcher:SetAllPoints(UIParent)
catcher:SetFrameStrata("FULLSCREEN_DIALOG")
catcher:RegisterForClicks("AnyUp")
catcher:Hide()
table.insert(UISpecialFrames, "HousingRoomAmbiencePicker")
HRA.picker = catcher

local win = CreateFrame("Frame", nil, catcher, "BackdropTemplate")
win:SetSize(440, WIN_H)
win:SetPoint("CENTER")
win:EnableMouse(true) -- or clicks on the window would reach the catcher
HRA.SkinWindow(win, "PICK_TITLE_MUSIC")

local kind -- "music" or "ambience"
local mine -- true picking from your own songs
local helping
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

-- How to add songs shows by itself while there are none.
local help = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
help:SetPoint("TOPLEFT", 20, -92)
help:SetPoint("RIGHT", -20, 0)
help:SetJustifyH("LEFT")
help:SetSpacing(4)
help:SetText(HRA.L["MY_HELP"])

-- Where the unpacked folder goes, under the text. The picture fills only a part
-- of its file, whose sides have to be powers of two.
local helpPic = win:CreateTexture(nil, "ARTWORK")
helpPic:SetTexture("Interface\\AddOns\\HousingRoomAmbience\\MusicTools\\addons-folder-game.png")
helpPic:SetTexCoord(0, 410 / 512, 0, 114 / 256)
helpPic:SetSize(400, 111)
helpPic:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -8)

local btnUse = HRA.MakeButton(win, "PICK_ADD", 130, 22)
btnUse:SetPoint("BOTTOMLEFT", 12, 10)
local btnClose = HRA.MakeButton(win, "CLOSE", 70, 22)
btnClose:SetPoint("BOTTOMRIGHT", -12, 10)
local btnHelp = HRA.MakeButton(win, "PICK_HELP", 130, 22)
btnHelp:SetPoint("RIGHT", btnClose, "LEFT", -4, 0)

local Render, EditSong

local rows = HRA.MakeRowPool(list, ROW_H, function(row)
    row.time = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.time:SetWidth(TIME_W)
    row.time:SetJustifyH("RIGHT")
    row.time:SetPoint("RIGHT", -6, 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if mine then
                EditSong(self.id)
            end
            return
        end
        selected = self.id
        HRA.Preview(selected, kind)
        Render()
    end)
end)

local function RenderRow(i, entry)
    local row = rows.Get(i)
    row.id = entry.id
    row.text:SetText(entry.text)
    row.text:SetPoint("RIGHT", entry.seconds and -(TIME_W + 12) or -6, 0)
    row.time:SetText(entry.seconds and HRA.SongTime(entry.seconds) or "")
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

-- A song that's gone turns red. To know that the game has to try the file, so only
-- the rows on screen ask.
local function MarkMissing()
    if not mine then
        return
    end
    local top = scroll:GetVerticalScroll()
    local last = math.ceil((top + scroll:GetHeight()) / ROW_H)
    for i = math.floor(top / ROW_H) + 1, math.min(last, #results) do
        local id = results[i].id
        if HRA.MySongMissing(id) then
            rows.Get(i).text:SetText(HRA.SoundName(id))
        end
    end
end
scroll:HookScript("OnVerticalScroll", MarkMissing)

function Render()
    for i, entry in ipairs(results) do
        RenderRow(i, entry)
    end
    rows.Finish(#results)
    MarkMissing()
    btnUse:SetEnabled(selected ~= nil and not btnUse.full and not HRA.MySongMissing(selected))
end

-- Says whether the list is full now.
local function Add(id, text, seconds)
    results[#results + 1] = { id = id, text = text, seconds = seconds }
    return #results == MAX_ROWS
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
        for _, id in ipairs(e[kind] or {}) do
            -- a muted room's silence shows as the switch in the room window, so skip it
            if not seen[id] and id ~= HRA.SILENCE then
                if not next(seen) then
                    Add(nil, HRA.L["PICK_IN_HOUSE"])
                end
                seen[id] = true
                Add(id, "   " .. HRA.SoundName(id), kind == "music" and HRA.MusicLength(id))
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

-- Takes >70 and <30 out of the words and hands back the two limits in seconds. A
-- lone > or < is somebody still typing, so it goes too and sets nothing.
local function TakeLengths(words)
    local over, under
    for i = #words, 1, -1 do
        local sign, seconds = words[i]:match("^([<>])(%d*)$")
        if sign then
            table.remove(words, i)
            if sign == ">" then
                over = tonumber(seconds) or over
            else
                under = tonumber(seconds) or under
            end
        end
    end
    return over, under
end

-- A song of your own can be without a length, and no limit fits that.
local function InLimits(seconds, over, under)
    return (not over or seconds and seconds > over) and (not under or seconds and seconds < under)
end

local function ListMusic(words, over, under)
    for id, length, path in HRA.MUSIC_LIST:gmatch("(%d+);(%d+);([^\n]+)") do
        local seconds = tonumber(length)
        if Matches(path, words) and InLimits(seconds, over, under) then
            if Add(tonumber(id), path, seconds) then
                break
            end
        end
    end
end

local function ListAmbience(words)
    for id, path in HRA.AMBIENCE_LIST:gmatch("(%d+);([^\n]+)") do
        if Matches(path, words) and Add(tonumber(id), path) then
            break
        end
    end
end

local function ListMine(words, over, under)
    for _, song in ipairs(HRA.MySongList()) do
        local seconds = song.length
        if Matches(song.name:lower(), words) and InLimits(seconds, over, under) then
            Add(song.file, song.name, seconds)
        end
    end
end

local function Search(text)
    wipe(results)
    local words = {}
    for word in text:lower():gmatch("%S+") do
        words[#words + 1] = word
    end
    local music = kind == "music"
    local over, under
    if music or mine then
        over, under = TakeLengths(words)
    end
    if mine then
        ListMine(words, over, under)
        status:SetText(HRA.L["PICK_MINE"])
    elseif #words == 0 and not over and not under then
        ListInHouse()
        if kind == "ambience" then
            Add(nil, HRA.L["PICK_QUICK"])
            for _, pick in ipairs(HRA.QUICK_AMBIENCE) do
                Add(pick.id, "   " .. HRA.L[pick.key])
            end
        end
        status:SetText(HRA.L[music and "PICK_EMPTY_MUSIC" or "PICK_EMPTY_AMBIENCE"])
    else
        if music then
            ListMusic(words, over, under)
        else
            ListAmbience(words)
        end
        status:SetText(string.format(HRA.L[#results == MAX_ROWS and "PICK_FIRST_X" or "PICK_FOUND_X"], #results))
    end
    local showHelp = mine and (helping or HRA.MySongList()[1] == nil)
    help:SetShown(showHelp)
    helpPic:SetShown(showHelp)
    win:SetHeight(showHelp and HELP_H or WIN_H)
    scroll:SetShown(not showHelp)
    Render() -- first, since the scroll below marks the rows it shows
    scroll:SetVerticalScroll(0)
end

btnHelp:SetScript("OnClick", function()
    helping = not helping
    Search(searchBox:GetText())
end)

function EditSong(file)
    HRA.OpenSongEdit(file, function()
        if selected == file and not HRA.MySong(file) then
            selected = nil
            HRA.Preview(nil)
        end
        Search(searchBox:GetText())
    end)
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
    local fits, had = onPick(selected)
    btnUse.full = not fits
    local key = had and "PICK_HAD_X" or fits and "PICK_ADDED_X" or "PICK_ADDED_FULL_X"
    status:SetText(string.format(HRA.L[key], HRA.SoundName(selected)))
    Render()
end)

-- forKind is "music" or "ambience". done(id) runs on each pick and answers false
-- once the list is full, then true if the sound was on it already. fromMine
-- lists your own songs, and then the id is a file name.
function HRA.OpenPicker(forKind, done, full, fromMine)
    kind = forKind
    mine, helping = fromMine or false, false
    btnHelp:SetShown(mine)
    onPick = done
    selected = nil
    btnUse.full = full
    win.title:SetText(
        HRA.L[mine and "PICK_TITLE_MINE" or kind == "music" and "PICK_TITLE_MUSIC" or "PICK_TITLE_AMBIENCE"]
    )
    searchHint:SetText(
        HRA.L[mine and "PICK_HINT_MINE" or kind == "music" and "PICK_HINT_MUSIC" or "PICK_HINT_AMBIENCE"]
    )
    catcher:Show()
    -- SetText only fires OnTextChanged on a change, so search by hand
    searchBox:SetText("")
    Search("")
    searchBox:SetFocus()
end
