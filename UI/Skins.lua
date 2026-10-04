local _, HRA = ...

HRA.COLORS = {
    frame = { 0.85, 0.70, 0.15 },
    sep = { 0.55, 0.50, 0.10 },
    muted = { 0.75, 0.75, 0.75 },
    dim = { 0.49, 0.46, 0.42 },
    white = { 0.95, 0.93, 0.89 },
    tipGold = { 1.00, 0.82, 0.00 },
}

function HRA.RGBA(c, a)
    return c[1], c[2], c[3], a
end

-- SetBackdrop copies the table, so every frame can share these.
HRA.BACKDROP_THIN = {
    bgFile = "Interface/Buttons/WHITE8X8",
    edgeFile = "Interface/Buttons/WHITE8X8",
    edgeSize = 1,
}
HRA.BACKDROP_EDGE = { edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 1 }
local BACKDROP_THIN = HRA.BACKDROP_THIN

local BTN = {
    fill = { 0.11, 0.09, 0.06, 0.92 },
    fillHover = { 0.18, 0.15, 0.09, 0.95 },
    fillDown = { 0.05, 0.04, 0.03, 1.00 },
    fillOn = { 0.36, 0.29, 0.07, 0.95 },
    edge = { 0.55, 0.45, 0.15, 0.80 },
    edgeHover = { 0.95, 0.80, 0.25, 1.00 },
    edgeOff = { 0.30, 0.26, 0.16, 0.50 },
}

local function PaintButton(b, hot)
    b:SetBackdropColor(unpack(hot and BTN.fillHover or b.active and BTN.fillOn or BTN.fill))
    if not b:IsEnabled() then
        b:SetBackdropBorderColor(unpack(BTN.edgeOff))
    else
        b:SetBackdropBorderColor(unpack((hot or b.active) and BTN.edgeHover or BTN.edge))
    end
end

-- Flat dark button with gold text and a thin bronze edge. key is a string key,
-- "" for a button whose text gets set later.
function HRA.MakeButton(parent, key, w, h)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    b:SetBackdrop(BACKDROP_THIN)
    -- SetText("") makes no font string of its own, so the label is made here
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetWordWrap(false)
    fs:SetPoint("LEFT", 4, 0)
    fs:SetPoint("RIGHT", -4, 0)
    b:SetFontString(fs)
    b:SetNormalFontObject(GameFontNormalSmall)
    b:SetHighlightFontObject(GameFontHighlightSmall)
    b:SetDisabledFontObject(GameFontDisableSmall)
    b:SetText(key ~= "" and HRA.L[key] or "")
    PaintButton(b, false)
    b:SetScript("OnEnter", function(self)
        PaintButton(self, self:IsEnabled())
    end)
    b:SetScript("OnLeave", function(self)
        PaintButton(self, false)
    end)
    b:SetScript("OnMouseDown", function(self)
        if self:IsEnabled() then
            self:SetBackdropColor(unpack(BTN.fillDown))
        end
    end)
    b:SetScript("OnMouseUp", function(self)
        PaintButton(self, self:IsEnabled() and self:IsMouseOver())
    end)
    b:SetScript("OnDisable", function(self)
        PaintButton(self, false)
    end)
    b:SetScript("OnEnable", function(self)
        PaintButton(self, false)
    end)
    return b
end

-- Lit fill and white text, for a button that works like a switch.
function HRA.SetButtonActive(b, on)
    b.active = on or nil
    b:SetNormalFontObject(on and GameFontHighlightSmall or GameFontNormalSmall)
    PaintButton(b, b:IsMouseOver() and b:IsEnabled())
end

-- key may be a function returning the key, for a button that changes what it does.
function HRA.Tip(frame, key)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(HRA.L[type(key) == "function" and key() or key], 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- Dark gradient body, 1px gold frame and a header strip with the title.
-- The frame needs BackdropTemplate.
function HRA.SkinWindow(f, titleKey)
    f:SetBackdrop(HRA.BACKDROP_EDGE)
    f:SetBackdropBorderColor(HRA.RGBA(HRA.COLORS.frame, 0.9))

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", -1, 1)
    bg:SetColorTexture(1, 1, 1, 1)
    bg:SetGradient("VERTICAL", CreateColor(0.03, 0.025, 0.02, 0.97), CreateColor(0.10, 0.08, 0.05, 0.97))

    local header = f:CreateTexture(nil, "BORDER")
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(24)
    header:SetColorTexture(1, 1, 1, 1)
    header:SetGradient("HORIZONTAL", CreateColor(0.45, 0.36, 0.08, 0.50), CreateColor(0.10, 0.09, 0.05, 0.05))

    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 1, -25)
    line:SetPoint("TOPRIGHT", -1, -25)
    line:SetColorTexture(HRA.RGBA(HRA.COLORS.frame, 0.8))

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("LEFT", f, "TOPLEFT", 10, -13)
    f.title:SetText(HRA.L[titleKey])
end

function HRA.MakeGlyphButton(parent, glyph)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(18, 18)
    b.glyph = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.glyph:SetAllPoints()
    b.glyph:SetText(glyph)
    b.glyph:SetTextColor(HRA.RGBA(HRA.COLORS.tipGold, 1))
    b:SetScript("OnEnter", function(self)
        self.glyph:SetTextColor(1, 1, 1, 1)
    end)
    b:SetScript("OnLeave", function(self)
        self.glyph:SetTextColor(HRA.RGBA(HRA.COLORS.tipGold, 1))
    end)
    return b
end

-- The glyph button with one of our svgs in place of the letter. Grey while
-- it's disabled. SetIcon swaps the art, for a play button that turns to stop,
-- and SetLit fills it gold with a dark icon, for a switch like shuffle.
function HRA.MakeIconButton(parent, file)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(18, 18)
    b.lit = b:CreateTexture(nil, "BACKGROUND")
    b.lit:SetAllPoints()
    b.lit:SetColorTexture(HRA.RGBA(HRA.COLORS.frame, 0.9))
    b.lit:Hide()
    b.icon = b:CreateVectorGraphics()
    b.icon:SetSize(12, 12)
    b.icon:SetPoint("CENTER")
    function b:SetIcon(name)
        self.icon:SetSVG("Interface\\AddOns\\HousingRoomAmbience\\Media\\" .. name .. ".svg")
    end
    local function Paint(self, hot)
        if not self:IsEnabled() then
            self.icon:SetVertexColor(0.4, 0.4, 0.4)
        elseif self.lit:IsShown() then
            self.icon:SetVertexColor(0.08, 0.06, 0.04)
        elseif hot then
            self.icon:SetVertexColor(1, 1, 1)
        else
            self.icon:SetVertexColor(HRA.RGBA(HRA.COLORS.tipGold, 1))
        end
    end
    function b:SetLit(on)
        self.lit:SetShown(on)
        Paint(self, self:IsMouseOver())
    end
    b:SetScript("OnEnter", function(self)
        Paint(self, true)
    end)
    b:SetScript("OnLeave", function(self)
        Paint(self, false)
    end)
    b:SetScript("OnEnable", function(self)
        Paint(self, self:IsMouseOver())
    end)
    b:SetScript("OnDisable", function(self)
        Paint(self, false)
    end)
    b:SetIcon(file)
    Paint(b, false)
    return b
end

function HRA.AddCloseButton(f)
    local close = HRA.MakeGlyphButton(f, "x")
    close:SetPoint("RIGHT", f, "TOPRIGHT", -6, -13)
    close:SetScript("OnClick", function()
        f:Hide()
    end)
end

function HRA.MakeRule(parent)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetHeight(1)
    t:SetColorTexture(HRA.RGBA(HRA.COLORS.sep, 0.25))
    return t
end

-- A UIPanelScrollFrame with a slim gold bar and its content child. The
-- caller anchors the scroll frame and fills the child.
function HRA.MakeScrollList(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local bar = scroll.ScrollBar
    bar.ScrollUpButton:SetAlpha(0)
    bar.ScrollUpButton:EnableMouse(false)
    bar.ScrollDownButton:SetAlpha(0)
    bar.ScrollDownButton:EnableMouse(false)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 8, -1)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 8, 1)
    bar:SetWidth(6)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0, 0, 0, 0.45)
    local thumb = bar:GetThumbTexture()
    thumb:SetTexture("Interface/Buttons/WHITE8X8")
    thumb:SetVertexColor(HRA.RGBA(HRA.COLORS.frame, 0.7))
    thumb:SetSize(6, 36)

    local child = CreateFrame("Frame", nil, scroll)
    child:SetHeight(1)
    scroll:SetScrollChild(child)
    return scroll, child
end

function HRA.MakeRow(parent, h)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(h)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 6, 0)
    row.text:SetPoint("RIGHT", -6, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    return row
end

-- The rows of a scroll list, made the first time they're needed. setup(row, i)
-- adds what a new row of this list has beyond MakeRow's. After filling rows 1
-- to n, Finish(n) hides the rest and sizes the list to them.
function HRA.MakeRowPool(list, h, setup)
    local rows = {}
    local pool = {}
    function pool.Get(i)
        local row = rows[i]
        if not row then
            row = HRA.MakeRow(list, h)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * h)
            row:SetPoint("RIGHT")
            if setup then
                setup(row, i)
            end
            rows[i] = row
        end
        row:Show()
        return row
    end
    function pool.Finish(n)
        for i = n + 1, #rows do
            rows[i]:Hide()
        end
        list:SetHeight(math.max(n, 1) * h)
    end
    return pool
end

-- Draggable by its body, the centre offset from UIParent saved in
-- settings[key]. Returns the function that puts it back there.
function HRA.MakeMovable(f, key)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local cx, cy = UIParent:GetCenter()
        local fx, fy = f:GetCenter()
        HousingRoomAmbienceDB.settings[key] = { fx - cx, fy - cy }
    end)
    return function(defaultX, defaultY)
        local pos = HousingRoomAmbienceDB.settings[key]
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", pos and pos[1] or defaultX, pos and pos[2] or defaultY)
    end
end
