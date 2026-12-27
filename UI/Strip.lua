local _, HRA = ...

-- The now playing strip. Up in a house that has sounds, or in your own so the
-- owner can reach the window. The meter is an animation the client runs, so
-- nothing here ticks.

local W, H = 440, 46
local TEXT_X = 28 -- where the icons of the two lines start, past the meter
local DIM = HRA.COLORS.dim
local DIM_CODE = string.format("|cff%02x%02x%02x", DIM[1] * 255, DIM[2] * 255, DIM[3] * 255)

local strip = CreateFrame("Frame", "HousingRoomAmbienceStrip", UIParent, "BackdropTemplate")
strip:SetSize(W, H)
strip:SetFrameStrata("MEDIUM")
strip:SetClampedToScreen(true)
strip:SetBackdrop(HRA.BACKDROP_THIN)
strip:SetBackdropColor(0.05, 0.035, 0.024, 0.92)
strip:Hide()
local ApplyPos = HRA.MakeMovable(strip, "stripPos")

function HRA.ApplyStripPos()
    ApplyPos(0, -220)
end

-- Three bars bouncing at their own pace, like a level meter.
local meter = {}
for i, beat in ipairs({ 0.38, 0.52, 0.44 }) do
    local bar = strip:CreateTexture(nil, "OVERLAY")
    bar:SetSize(2, 13)
    bar:SetPoint("BOTTOMLEFT", strip, "LEFT", 9 + (i - 1) * 4, -7)
    bar:SetColorTexture(HRA.RGBA(HRA.COLORS.tipGold, 0.9))
    local bounce = bar:CreateAnimationGroup()
    bounce:SetLooping("BOUNCE")
    local grow = bounce:CreateAnimation("Scale")
    grow:SetOrigin("BOTTOM", 0, 0)
    grow:SetScaleFrom(1, 0.25)
    grow:SetScaleTo(1, 1)
    grow:SetDuration(beat)
    grow:SetSmoothing("IN_OUT")
    meter[i] = { bar = bar, bounce = bounce }
end

-- The controls, left to right. Which of them show changes with the room, so
-- LayoutControls lines up the shown ones.
local controls = CreateFrame("Frame", nil, strip)
controls:SetHeight(20)
controls:SetPoint("RIGHT", -6, 0)

local btnPrev = HRA.MakeIconButton(controls, "prev")
local btnPlay = HRA.MakeIconButton(controls, "stop")
local btnNext = HRA.MakeIconButton(controls, "next")
local btnShuffle = HRA.MakeIconButton(controls, "shuffle")
local sep = CreateFrame("Frame", nil, controls)
sep:SetSize(9, 18)
local sepLine = sep:CreateTexture(nil, "ARTWORK")
sepLine:SetSize(1, 14)
sepLine:SetPoint("CENTER")
sepLine:SetColorTexture(HRA.RGBA(DIM, 0.45))

local btnMute = CreateFrame("Button", nil, controls)
btnMute:SetSize(18, 18)
local speaker = btnMute:CreateTexture(nil, "ARTWORK")
speaker:SetSize(16, 16)
speaker:SetPoint("CENTER")
speaker:SetTexture("Interface\\Common\\VoiceChat-Speaker")
btnMute:SetHighlightTexture("Interface\\Common\\VoiceChat-Speaker", "ADD")
local muteMark = btnMute:CreateTexture(nil, "OVERLAY")
muteMark:SetAllPoints(speaker)
muteMark:SetTexture("Interface\\Common\\VoiceChat-Muted")

local btnEdit = HRA.MakeIconButton(controls, "pencil")
local ROW = { btnPrev, btnPlay, btnNext, btnShuffle, sep, btnMute, btnEdit }

local function LayoutControls()
    local x = 0
    for _, b in ipairs(ROW) do
        if b:IsShown() then
            b:ClearAllPoints()
            b:SetPoint("LEFT", controls, "LEFT", x, 0)
            x = x + b:GetWidth() + 2
        end
    end
    controls:SetWidth(math.max(x - 2, 1))
end

btnPrev:SetScript("OnClick", function()
    HRA.SkipTrack(-1)
end)
btnNext:SetScript("OnClick", function()
    HRA.SkipTrack(1)
end)
btnPlay:SetScript("OnClick", HRA.ToggleMusic)
btnShuffle:SetScript("OnClick", HRA.ToggleShuffle)
btnEdit:SetScript("OnClick", HRA.ToggleRoomWindow)
HRA.Tip(btnPrev, "STRIP_TT_PREV")
HRA.Tip(btnNext, "STRIP_TT_NEXT")
HRA.Tip(btnPlay, function()
    return select(5, HRA.NowPlaying()) and "STRIP_TT_PLAY" or "STRIP_TT_STOP"
end)
HRA.Tip(btnShuffle, "STRIP_TT_SHUFFLE")
HRA.Tip(btnEdit, "STRIP_TT_EDIT")

btnMute:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btnMute:SetScript("OnClick", function(self, button)
    if button == "LeftButton" then
        HRA.ToggleHouseMute()
        return
    end
    MenuUtil.CreateContextMenu(self, function(_, root)
        root:CreateCheckbox(HRA.L["STRIP_MUTE_HOUSE"], function()
            local h = HRA.GetHouse(HRA.house)
            return h and h.muted
        end, HRA.ToggleHouseMute)
        root:CreateCheckbox(HRA.L["SET_MUTE_ALL"], function()
            return HousingRoomAmbienceDB.settings.muteAll
        end, HRA.ToggleMuteAll)
        root:CreateButton(HRA.L["STRIP_OPEN_WINDOW"], HRA.ToggleRoomWindow)
        root:CreateButton(HRA.L["WIN_TT_SETTINGS"], HRA.ToggleSettings)
        if not HRA.isOwner and HRA.house then
            root:CreateButton(HRA.L["STRIP_BLOCK_HOUSE"], function()
                HRA.BlockHouse(HRA.house)
                HRA.Print(HRA.L["BLOCKED_NOTICE"])
            end)
        end
    end)
end)
HRA.Tip(btnMute, "STRIP_TT_MUTE")

-- The room's tag at the end of the top line.
local TOP_Y, SUB_Y = -8, -26
local tag = CreateFrame("Frame", nil, strip, "BackdropTemplate")
tag:SetHeight(14)
tag:SetBackdrop(HRA.BACKDROP_EDGE)
tag:SetBackdropBorderColor(HRA.RGBA(DIM, 0.6))
local tagText = tag:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
tagText:SetPoint("CENTER", 0, 0)

-- One line of the strip, an icon and its text. The text's right end is set
-- in Place, once the controls know how wide they are.
local function Line(icon, y, font)
    local mark = strip:CreateVectorGraphics()
    mark:SetSVG("Interface\\AddOns\\HousingRoomAmbience\\Media\\" .. icon .. ".svg")
    mark:SetSize(12, 12)
    mark:SetPoint("TOPLEFT", TEXT_X, y)
    local fs = strip:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint("TOPLEFT", TEXT_X + 17, y)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return mark, fs
end
local flame, ambLine = Line("flame", TOP_Y, "GameFontNormal")
local note, subLine = Line("note", SUB_Y, "GameFontHighlightSmall")

-- Room for the 1:05/3:20 text.
local TIME_W = 58
local timeText = strip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
local shownSecond -- so the text only gets set when the second changes

-- From the house ticker.
function HRA.RefreshStripTime()
    if not timeText:IsVisible() then
        return
    end
    local at, len = HRA.TrackTime()
    at = math.floor(at)
    if at ~= shownSecond then
        shownSecond = at
        timeText:SetText(HRA.SongTime(at) .. "/" .. HRA.SongTime(len))
    end
end

-- Both lines run up to the controls, the top one up to the tag before them and
-- the bottom one up to the time.
local function Place()
    local right = 6 + controls:GetWidth() + 8
    tag:ClearAllPoints()
    tag:SetPoint("TOPRIGHT", -right, TOP_Y + 1)
    ambLine:SetPoint("TOPRIGHT", -(right + tag:GetWidth() + 6), TOP_Y)
    timeText:SetPoint("TOPRIGHT", -right, SUB_Y)
    subLine:SetPoint("TOPRIGHT", -(right + (timeText:IsShown() and TIME_W + 6 or 0)), SUB_Y)
end

-- Full names on hover, since both lines get cut short.
strip:SetScript("OnEnter", function(self)
    local ambience, track, pos, n = HRA.NowPlaying()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(strip.place or "", HRA.RGBA(HRA.COLORS.tipGold, 1))
    if ambience then
        GameTooltip:AddLine(string.format(HRA.L["STRIP_AMBIENCE_X"], HRA.SoundNames(ambience)), 1, 1, 1, true)
    end
    if track and track ~= HRA.SILENCE then
        GameTooltip:AddLine(string.format(HRA.L["STRIP_TRACK_X_Y_Z"], pos, n, HRA.SoundName(track)), 1, 1, 1)
    end
    GameTooltip:Show()
end)
strip:SetScript("OnLeave", GameTooltip_Hide)

local function PlayMeter(on)
    for _, m in ipairs(meter) do
        m.bar:SetShown(on)
        if on then
            m.bounce:Play()
        else
            m.bounce:Stop()
        end
    end
end

local function HouseName(h)
    return h and h.owner and string.format(HRA.L["STRIP_HOUSE_X"], h.owner) or HRA.L["STRIP_HOUSE"]
end

-- What keeps the strip away while it's switched on, as the line to print, or
-- nil when it's up.
local function WhyAway()
    if HRA.quiet then
        return "SLASH_STRIP_QUIET"
    elseif not HRA.house then
        return "SLASH_STRIP_NO_HOUSE"
    end
    local h = HRA.GetHouse(HRA.house)
    if not (HRA.isOwner or h and (h.default or next(h.rooms))) then
        return "SLASH_STRIP_NO_SOUNDS"
    end
end

-- The slash command and the minimap button.
function HRA.ToggleStrip()
    local s = HousingRoomAmbienceDB.settings
    s.stripHidden = not s.stripHidden
    HRA.RefreshStrip()
    HRA.RefreshSettings()
    HRA.Print(HRA.L[s.stripHidden and "SLASH_STRIP_HIDDEN" or WhyAway() or "SLASH_STRIP_SHOWN"])
end

-- Text takes its colour, an icon a tint. A font string has SetVertexColor
-- too, so the text test comes first.
local function Paint(region, lit, color)
    local c = lit and color or DIM
    if region.SetTextColor then
        region:SetTextColor(c[1], c[2], c[3])
    else
        region:SetVertexColor(c[1], c[2], c[3])
    end
end

function HRA.RefreshStrip()
    local h = HRA.GetHouse(HRA.house)
    local s = HousingRoomAmbienceDB.settings
    if s.stripHidden or WhyAway() then
        strip:Hide()
        PlayMeter(false)
        return
    end
    strip:Show()

    local ambience, track, pos, n, stopped = HRA.NowPlaying()
    local muted = s.muteAll or (h and h.muted) or false
    local room = HRA.room and h and h.rooms[HRA.room]
    strip.place = room and HRA.RoomName(HRA.room, room) or HouseName(h)
    tagText:SetText(room and strip.place:upper() or HRA.L["STRIP_TAG_HOUSE"])
    tag:SetWidth(tagText:GetUnboundedStringWidth() + 10)

    ambLine:SetText(ambience and HRA.SoundNames(ambience) or HRA.L["STRIP_NO_AMBIENCE"])
    Paint(flame, ambience and not muted, HRA.COLORS.tipGold)
    Paint(ambLine, ambience and not muted, HRA.COLORS.tipGold)

    -- A silent room plays the game's silent track and has nothing to skip.
    -- No list at all leaves the housing music on.
    local music = track ~= nil and track ~= HRA.SILENCE
    if music then
        local name = HRA.SoundName(track)
        subLine:SetText(n > 1 and string.format("%s  %s%d/%d|r", name, DIM_CODE, pos, n) or name)
    else
        subLine:SetText(HRA.L[track and "SILENCE" or "WIN_NO_MUSIC"])
    end
    Paint(note, music and not muted and not stopped, HRA.COLORS.tipGold)
    Paint(subLine, music and not muted, HRA.COLORS.white)

    strip:SetBackdropBorderColor(HRA.RGBA(muted and DIM or HRA.COLORS.frame, muted and 0.5 or 0.75))
    PlayMeter(not muted and (ambience ~= nil or music and not stopped))
    muteMark:SetShown(muted)

    btnPrev:SetShown(music)
    btnPlay:SetShown(music)
    btnNext:SetShown(music)
    btnShuffle:SetShown(music and n > 1)
    sep:SetShown(music)
    btnPrev:SetEnabled(n > 1)
    btnNext:SetEnabled(n > 1)
    btnPlay:SetIcon(stopped and "play" or "stop")
    btnShuffle:SetLit(s.shuffle)
    btnEdit:SetShown(HRA.isOwner)
    LayoutControls()
    timeText:SetShown(HRA.TrackTime() ~= nil)
    Place()
    shownSecond = nil
    HRA.RefreshStripTime()
end
