local _, HRA = ...

-- Anyone can open this to see what's set, but only the owner standing in the
-- house can change anything.

local COL, PAD, ROW_H = 300, 14, 20
local W = 2 * COL + 3 * PAD
local TOP = 88 -- where the two columns start, under the page buttons and note
local GRID_COLS, GRID_SIZE = 3, 12 -- the first twelve quick picks
local GRID_ROWS = math.ceil(GRID_SIZE / GRID_COLS)
local LAYERS_TOP = 26 -- the room's ambience sounds, with the grid under them
local GRID_TOP = LAYERS_TOP + HRA.MAX_AMBIENCE * ROW_H + 6
local SEC_H = GRID_TOP + GRID_ROWS * 26 + 4 + 22

local win = CreateFrame("Frame", "HousingRoomAmbienceWindow", UIParent, "BackdropTemplate")
win:SetSize(W, TOP + SEC_H + PAD)
win:SetFrameStrata("DIALOG")
win:SetClampedToScreen(true)
win:Hide()
table.insert(UISpecialFrames, "HousingRoomAmbienceWindow")
HRA.SkinWindow(win, "WIN_TITLE")
HRA.AddCloseButton(win)
local ApplyPos = HRA.MakeMovable(win, "windowPos")

local btnSettings = CreateFrame("Button", nil, win)
btnSettings:SetSize(16, 16)
btnSettings:SetPoint("RIGHT", win, "TOPRIGHT", -30, -13)
btnSettings:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
btnSettings:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton", "ADD")
btnSettings:SetScript("OnClick", function()
    HRA.ToggleSettings()
end)
HRA.Tip(btnSettings, "WIN_TT_SETTINGS")

local page = "room" -- which page is up, "room" or "H"

local function EntryKey()
    return page == "room" and HRA.room or "H"
end

local function CanEdit()
    return HRA.isOwner and HRA.house ~= nil and EntryKey() ~= nil
end

local function Entry()
    local h = HRA.GetHouse(HRA.house)
    local key = EntryKey()
    return h and key and HRA.GetEntry(h, key)
end

-- A column shows the public sound or your own, by which of its two buttons is
-- lit. Only the owner gets the switch.
local function ColumnEntry(col)
    if col.mine and CanEdit() then
        return HRA.GetMine(EntryKey())
    end
    return Entry()
end

local function Edit(col, field, value)
    local edit = col.mine and HRA.EditMine or HRA.EditEntry
    edit(EntryKey(), field, value)
end

local btnRoom = HRA.MakeButton(win, "WIN_THIS_ROOM", 140, 22)
btnRoom:SetPoint("TOPLEFT", PAD, -34)
local btnHouse = HRA.MakeButton(win, "WIN_WHOLE_HOUSE", 140, 22)
btnHouse:SetPoint("LEFT", btnRoom, "RIGHT", 4, 0)
HRA.Tip(btnHouse, "WIN_TT_WHOLE_HOUSE")

local note = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
note:SetPoint("TOPLEFT", PAD, -66)
note:SetPoint("RIGHT", -PAD, 0)
note:SetJustifyH("LEFT")
note:SetTextColor(HRA.RGBA(HRA.COLORS.muted, 1))

local function ViewButton(col, key, tipKey, mine)
    local b = HRA.MakeButton(col, key, 58, 18)
    HRA.Tip(b, tipKey)
    b:SetScript("OnClick", function()
        col.mine = mine
        HRA.RefreshRoomWindow()
    end)
    return b
end

-- One column: a gold heading with a faint rule, a line in large type under it
-- and a full width button at the bottom.
local function Column(x, headKey, buttonKey)
    local col = CreateFrame("Frame", nil, win)
    col:SetSize(COL, SEC_H)
    col:SetPoint("TOPLEFT", x, -TOP)
    local head = col:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("TOPLEFT")
    head:SetText(HRA.L[headKey])
    col.head = head
    local rule = HRA.MakeRule(col)
    rule:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -3)
    rule:SetPoint("RIGHT")
    col.current = col:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    col.current:SetPoint("TOPLEFT", 0, -28)
    col.current:SetPoint("RIGHT", -24, 0)
    col.current:SetJustifyH("LEFT")
    col.current:SetWordWrap(false)
    col.button = HRA.MakeButton(col, buttonKey, COL, 22)
    col.button:SetPoint("BOTTOMLEFT")
    col.buttonKey = buttonKey
    col.mineBtn = ViewButton(col, "WIN_MINE", "WIN_TT_MINE", true)
    col.mineBtn:SetPoint("TOPRIGHT", 0, 6)
    col.publicBtn = ViewButton(col, "WIN_PUBLIC", "WIN_TT_PUBLIC", nil)
    col.publicBtn:SetPoint("RIGHT", col.mineBtn, "LEFT", -4, 0)
    return col
end

local function SetCurrent(col, text, lit)
    col.current:SetText(text)
    col.current:SetTextColor(HRA.RGBA(lit and HRA.COLORS.tipGold or HRA.COLORS.muted, 1))
end

-- mine is what the column shows now, never true for a visitor.
local function RefreshView(col, editable)
    local mine = editable and col.mine
    col.mineBtn:SetShown(editable)
    col.publicBtn:SetShown(editable)
    HRA.SetButtonActive(col.mineBtn, mine)
    HRA.SetButtonActive(col.publicBtn, not mine)
    col.button:SetText(HRA.L[mine and "WIN_PICK_MINE" or col.buttonKey])
    return mine
end

-- Rows of sounds with the full path on hover and an x that runs remove(i).
local function SoundRows(parent, remove)
    return HRA.MakeRowPool(parent, ROW_H, function(row, i)
        row.text:SetPoint("RIGHT", -24, 0)
        row:SetScript("OnEnter", function(self)
            local path = HRA.MusicPath(self.id) or HRA.AmbiencePath(self.id)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(path or HRA.SoundName(self.id), 1, 1, 1, 1, true)
            if HRA.MySongMissing(self.id) then
                GameTooltip:AddLine(HRA.L["MY_TT_MISSING"], nil, nil, nil, true)
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row.remove = HRA.MakeGlyphButton(row, "x")
        row.remove:SetPoint("RIGHT", -2, 0)
        row.remove:SetScript("OnClick", function()
            remove(i)
        end)
    end)
end

-- Ambience on the left, a few sounds that play together, with a grid of common
-- ones.
local amb = Column(PAD, "WIN_AMBIENCE", "WIN_MORE_AMBIENCE")

local function Layers()
    local e = ColumnEntry(amb)
    return e and e.ambience or {}
end

local function RemoveLayer(i)
    local ids = CopyTable(Layers())
    table.remove(ids, i)
    Edit(amb, "ambience", ids)
end

-- Answers for the picker: false once the room is full, and whether the sound
-- was there already.
local function AddLayer(id)
    local ids = CopyTable(Layers())
    local had = tIndexOf(ids, id) ~= nil
    if #ids < HRA.MAX_AMBIENCE and not had then
        ids[#ids + 1] = id
        Edit(amb, "ambience", ids)
    end
    return #ids < HRA.MAX_AMBIENCE, had
end

amb.button:SetScript("OnClick", function()
    HRA.OpenPicker("ambience", AddLayer, false, amb.mine)
end)

local layerList = CreateFrame("Frame", nil, amb)
layerList:SetPoint("TOPLEFT", 0, -LAYERS_TOP)
layerList:SetWidth(COL)
local layerRows = SoundRows(layerList, RemoveLayer)

local grid = {}
local cellW = (COL - (GRID_COLS - 1) * 4) / GRID_COLS
for i = 1, GRID_SIZE do
    local pick = HRA.QUICK_AMBIENCE[i]
    local b = HRA.MakeButton(amb, pick.key, cellW, 22)
    local col, row = (i - 1) % GRID_COLS, math.floor((i - 1) / GRID_COLS)
    b:SetPoint("TOPLEFT", col * (cellW + 4), -GRID_TOP - row * 26)
    b:SetScript("OnClick", function()
        local at = tIndexOf(Layers(), pick.id)
        if at then
            RemoveLayer(at)
        else
            AddLayer(pick.id)
        end
    end)
    b.id = pick.id
    grid[i] = b
end

-- Music on the right, with its track list.
local music = Column(2 * PAD + COL, "WIN_MUSIC", "WIN_ADD_TRACKS")

local scroll, list = HRA.MakeScrollList(music)
scroll:SetPoint("TOPLEFT", 0, -56)
scroll:SetPoint("BOTTOMRIGHT", -16, 30)
list:SetWidth(COL - 16)

-- A muted page stores the silent track as its whole list. The window shows
-- that as the switch under the list and no tracks.
local function Muted()
    local e = ColumnEntry(music)
    return e and e.music and e.music[1] == HRA.SILENCE
end

local function Tracks()
    local e = ColumnEntry(music)
    return not Muted() and e and e.music or {}
end

local function RemoveTrack(i)
    local ids = CopyTable(Tracks())
    table.remove(ids, i)
    Edit(music, "music", ids)
end

local rows = SoundRows(list, RemoveTrack)

-- Add tracks and the mute share the bottom row. Tracks keep the
-- housing music quiet on their own, so the mute only matters without them.
local half = (COL - 4) / 2
music.button:SetWidth(half)
local btnMuteHousing = HRA.MakeButton(music, "WIN_MUTE_HOUSING", half, 22)
btnMuteHousing:SetPoint("BOTTOMRIGHT")
btnMuteHousing:SetScript("OnClick", function()
    Edit(music, "music", not Muted() and { HRA.SILENCE } or nil)
end)
HRA.Tip(btnMuteHousing, "WIN_TT_MUTE_HOUSING")

music.button:SetScript("OnClick", function()
    HRA.OpenPicker("music", function(id)
        -- Tracks() is empty on a muted page, so the first track replaces it
        local ids = CopyTable(Tracks())
        if #ids < HRA.MAX_TRACKS then
            ids[#ids + 1] = id
            Edit(music, "music", ids)
        end
        return #ids < HRA.MAX_TRACKS
    end, #Tracks() >= HRA.MAX_TRACKS, music.mine)
end)

-- Why the controls are grey, or which room the page is for.
local function NoteText(e, editable)
    if HRA.quiet then
        return HRA.L["WIN_NOTE_QUIET"]
    elseif not HRA.OnHousing() then
        return HRA.L["WIN_NOTE_OUTSIDE"]
    elseif not HRA.isOwner then
        return HRA.L["WIN_NOTE_VISITOR"]
    elseif page == "room" and not HRA.room then
        return HRA.L["WIN_NOTE_NO_ROOM"]
    elseif amb.mine or music.mine or not e and HRA.GetMine(EntryKey()) then
        return HRA.L["WIN_NOTE_MINE"]
    elseif page == "H" then
        return HRA.L["WIN_NOTE_HOUSE"]
    elseif HRA.room == HRA.YARD then
        return HRA.L["WIN_NOTE_YARD"]
    elseif editable and e then
        return string.format(HRA.L["WIN_NOTE_ROOM_X"], HRA.RoomName(HRA.room, e))
    end
    return HRA.L["WIN_NOTE_NEW_ROOM"]
end

local function RefreshAmbience(editable)
    local mine = RefreshView(amb, editable)
    local ids = Layers()
    local fits = #ids < HRA.MAX_AMBIENCE
    amb.head:SetText(
        #ids > 0 and string.format(HRA.L["WIN_AMBIENCE_X_OF_Y"], #ids, HRA.MAX_AMBIENCE) or HRA.L["WIN_AMBIENCE"]
    )
    SetCurrent(amb, #ids == 0 and HRA.L[mine and "WIN_NO_MINE" or "WIN_NO_AMBIENCE"] or "", false)
    for i, id in ipairs(ids) do
        local row = layerRows.Get(i)
        row.id = id
        row.text:SetText(HRA.SoundName(id))
        row.text:SetTextColor(HRA.RGBA(HRA.COLORS.tipGold, 1))
        row.remove:SetShown(editable)
    end
    layerRows.Finish(#ids)
    for _, b in ipairs(grid) do
        local on = tIndexOf(ids, b.id) ~= nil
        b:SetShown(not mine)
        b:SetEnabled(editable and (on or fits))
        HRA.SetButtonActive(b, on)
    end
    amb.button:SetEnabled(editable and fits)
end

-- The track playing now goes on top in large type and lit in the list, when
-- it's one of this page's. Otherwise the top line counts the tracks.
local function RefreshMusic(editable)
    local mine = RefreshView(music, editable)
    local ids = Tracks()
    local _, playing = HRA.NowPlaying()
    local playingHere
    for i, id in ipairs(ids) do
        local row = rows.Get(i)
        row.id = id
        row.text:SetText(i .. ".  " .. HRA.SoundName(id))
        if id == playing then
            playingHere = true
            row.text:SetTextColor(HRA.RGBA(HRA.COLORS.tipGold, 1))
        else
            row.text:SetTextColor(1, 1, 1)
        end
        row.remove:SetShown(editable)
    end
    rows.Finish(#ids)
    if playingHere then
        SetCurrent(music, HRA.SoundName(playing), true)
    elseif #ids > 0 then
        SetCurrent(music, string.format(HRA.L["WIN_TRACKS_X_OF_Y"], #ids, HRA.MAX_TRACKS), false)
    elseif mine then
        SetCurrent(music, HRA.L["WIN_NO_MINE"], false)
    elseif Muted() then
        SetCurrent(music, HRA.L["SILENCE"], false)
    else
        -- an empty room takes the whole house's music, and without that the
        -- housing music plays
        local h = HRA.GetHouse(HRA.house)
        local fromHouse = page == "room" and h and h.default and h.default.music
        SetCurrent(music, HRA.L[fromHouse and "WIN_HOUSE_MUSIC" or "WIN_NO_MUSIC"], false)
    end
    music.button:SetEnabled(editable and #ids < HRA.MAX_TRACKS)
    btnMuteHousing:SetShown(not mine)
    btnMuteHousing:SetEnabled(editable and #ids == 0)
    HRA.SetButtonActive(btnMuteHousing, Muted())
end

function HRA.RefreshRoomWindow()
    if not win:IsShown() then
        return
    end
    local e = Entry()
    local editable = CanEdit()
    HRA.SetButtonActive(btnRoom, page == "room")
    HRA.SetButtonActive(btnHouse, page == "H")
    note:SetText(NoteText(e, editable))
    RefreshAmbience(editable)
    RefreshMusic(editable)
end

local function ShowPage(which)
    page = which
    HRA.RefreshRoomWindow()
end
btnRoom:SetScript("OnClick", function()
    ShowPage("room")
end)
btnHouse:SetScript("OnClick", function()
    ShowPage("H")
end)

win:SetScript("OnShow", HRA.RefreshRoomWindow)

function HRA.ToggleRoomWindow()
    if win:IsShown() then
        win:Hide()
        return
    end
    ApplyPos(0, 60)
    win:Show()
end
