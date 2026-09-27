local ADDON, CM = ...

CM.VERSION = "0.1.0"

local DEFAULTS = {
    enabled = true,
}

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")

f:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" and (...) == ADDON then
        ChamberlainMinstrelDB = ChamberlainMinstrelDB or {}
        for k, v in pairs(DEFAULTS) do
            if ChamberlainMinstrelDB[k] == nil then
                ChamberlainMinstrelDB[k] = v
            end
        end
    end
end)

SLASH_CM1 = "/cm"
SlashCmdList["CM"] = function(msg)
    if msg == "version" then
        print(ADDON .. " v" .. CM.VERSION)
    else
        print(ADDON .. ": unknown command. Try /cm version")
    end
end
