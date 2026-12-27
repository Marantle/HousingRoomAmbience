local _, HRA = ...

-- Name, length or off the list, for one of your own songs. Opens over the picker
-- from a right click there and goes away with it.

local win = CreateFrame("Frame", nil, HRA.picker, "BackdropTemplate")
win:SetSize(340, 136)
win:SetPoint("CENTER")
win:SetFrameLevel(HRA.picker:GetFrameLevel() + 100)
win:EnableMouse(true) -- same as the picker, or a click here would close both
HRA.SkinWindow(win, "MY_EDIT_TITLE")
win:Hide()

local file, onDone

local function Row(y, labelKey, w, maxLetters)
    local label = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", 14, y - 4)
    label:SetText(HRA.L[labelKey])
    local box = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
    box:SetSize(w, 20)
    box:SetAutoFocus(false)
    box:SetMaxLetters(maxLetters)
    box:SetPoint("TOPLEFT", 80, y)
    return box
end

local nameBox = Row(-38, "MY_EDIT_NAME", 240, 60)
local lengthBox = Row(-66, "MY_EDIT_LENGTH", 60, 6)
HRA.Tip(lengthBox, "MY_EDIT_LENGTH_TT")

-- "3:25", "3.25" or plain seconds. Empty clears it and a typo keeps the old one.
local function ReadLength(text)
    if text == "" then
        return nil
    end
    local min, sec = text:match("^(%d+)[:.](%d%d)$")
    local seconds = min and min * 60 + sec or tonumber(text:match("^%d+$"))
    return seconds and seconds > 0 and seconds or HRA.MySong(file).length
end

local function Save()
    HRA.SaveMySong(file, nameBox:GetText(), ReadLength(lengthBox:GetText()))
    win:Hide()
    onDone()
end

for _, box in ipairs({ nameBox, lengthBox }) do
    box:SetScript("OnEnterPressed", Save)
    box:SetScript("OnEscapePressed", function()
        win:Hide()
    end)
end
nameBox:SetScript("OnTabPressed", function()
    lengthBox:SetFocus()
end)
lengthBox:SetScript("OnTabPressed", function()
    nameBox:SetFocus()
end)

local btnRemove = HRA.MakeButton(win, "MY_EDIT_REMOVE", 120, 22)
btnRemove:SetPoint("BOTTOMLEFT", 12, 10)
HRA.Tip(btnRemove, "MY_EDIT_REMOVE_TT")
btnRemove:SetScript("OnClick", function()
    HRA.RemoveMySong(file)
    win:Hide()
    onDone()
end)

local btnCancel = HRA.MakeButton(win, "MY_EDIT_CANCEL", 70, 22)
btnCancel:SetPoint("BOTTOMRIGHT", -12, 10)
btnCancel:SetScript("OnClick", function()
    win:Hide()
end)

local btnSave = HRA.MakeButton(win, "MY_EDIT_SAVE", 80, 22)
btnSave:SetPoint("RIGHT", btnCancel, "LEFT", -4, 0)
btnSave:SetScript("OnClick", Save)

-- closing the picker only hides this with it, and it mustn't be back next time
win:SetScript("OnHide", win.Hide)

function HRA.OpenSongEdit(song, done)
    file, onDone = song, done
    local s = HRA.MySong(song)
    nameBox:SetText(s.name)
    lengthBox:SetText(s.length and HRA.SongTime(s.length) or "")
    win:Show()
    nameBox:SetFocus()
end
