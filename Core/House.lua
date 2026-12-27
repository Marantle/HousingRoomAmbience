local _, HRA = ...

-- Saved data, one entry per house keyed "<neighborhoodGUID>:<plotID>":
--   { owner = "Name", mine = true, muted = true,
--     default = { ambience = { id, ... }, music = { id, ... }, ts = t },
--     rooms = { ["Housing-2-3-8"] = { n = 1, ambience = { ... }, music = { ... }, ts = t } } }
-- mine marks a house whose sounds we set ourselves, muted a house the player
-- hushed. ts is the owner's server time of the last change to that one entry,
-- which is what lets copies sync in any order. An entry with no sounds left
-- stays with its ts, or an older copy of it would come back from somebody else.

HRA.house = nil -- key of the house you stand in, nil until the game says
HRA.houseOwner = nil
HRA.isOwner = false
HRA.room = nil -- the game's GUID for the room you stand in, or YARD

-- The yard goes in h.rooms like a room, under a key no GUID can have.
HRA.YARD = "Y"

-- There is no event for walking between rooms, so this polls. Only in a
-- house or its yard, and a tick that finds the same room does nothing but
-- keep the sounds going.
local TICK = 0.5
local ticker
local grouped = false
local inYard = false

-- Up to 0.13 an entry had one ambience sound, saved as the bare id or file name.
local function ListAmbience(e)
    if e and e.ambience and type(e.ambience) ~= "table" then
        e.ambience = { e.ambience }
    end
end

function HRA.UpdateSaved()
    local db = HousingRoomAmbienceDB
    for _, h in pairs(db.houses) do
        ListAmbience(h.default)
        for _, e in pairs(h.rooms) do
            ListAmbience(e)
        end
    end
    for _, picks in pairs(db.mySounds) do
        for _, e in pairs(picks) do
            ListAmbience(e)
        end
    end
end

function HRA.GetHouse(key)
    return key and HousingRoomAmbienceDB.houses[key]
end

function HRA.MakeHouse(key)
    local houses = HousingRoomAmbienceDB.houses
    houses[key] = houses[key] or { rooms = {} }
    return houses[key]
end

-- target is a room GUID or "H" for the house default.
function HRA.GetEntry(h, target)
    if target == "H" then
        return h.default
    end
    return h.rooms[target]
end

function HRA.PutEntry(h, target, e)
    if target == "H" then
        h.default = e
    else
        h.rooms[target] = e
    end
end

-- The game has no room names, so a room goes by the order it got its first
-- sound in.
function HRA.RoomName(target, e)
    if target == HRA.YARD then
        return HRA.L["YARD"]
    end
    return string.format(HRA.L["ROOM_X"], e.n or 0)
end

-- Per kind, the room's own sound wins and the house defualt fills in, and in
-- both your own files go before the public sound. With
-- Chamberlain loaded nothing plays, since both would want the one music slot
-- and their ambience would play over each other.
local function Resolve()
    local h = HRA.GetHouse(HRA.house)
    if HRA.quiet or not HRA.house or h and h.muted then
        return
    end
    if HousingRoomAmbienceDB.settings.muteAll or HRA.IsBlocked(HRA.house) then
        return
    end
    local room = h and HRA.room and h.rooms[HRA.room]
    local default = h and h.default
    local roomAmbience, roomMusic = HRA.MySounds(HRA.room)
    local houseAmbience, houseMusic = HRA.MySounds("H")
    local ambience = roomAmbience or room and room.ambience or houseAmbience or default and default.ambience
    local music = roomMusic or room and room.music or houseMusic or default and default.music
    return ambience, music
end

function HRA.Refresh()
    HRA.SetSounds(Resolve())
    HRA.RefreshRoomWindow()
end

function HRA.ToggleMuteAll()
    local s = HousingRoomAmbienceDB.settings
    s.muteAll = not s.muteAll
    HRA.Refresh()
end

-- A blocked house is forgotten and stays out: nothing of it plays, gets
-- stored or goes on to others. blocked holds the owner's name for the list in
-- Settings.
function HRA.IsBlocked(key)
    return key ~= nil and HousingRoomAmbienceDB.blocked[key] ~= nil
end

function HRA.BlockHouse(key)
    local h = HRA.GetHouse(key)
    HousingRoomAmbienceDB.blocked[key] = h and h.owner or HRA.houseOwner or true
    HousingRoomAmbienceDB.houses[key] = nil
    HRA.Refresh()
end

function HRA.UnblockHouse(key)
    HousingRoomAmbienceDB.blocked[key] = nil
    if key == HRA.house then
        HRA.RequestHouse(key)
    end
    HRA.Refresh()
end

function HRA.ToggleHouseMute()
    local h = HRA.GetHouse(HRA.house) or HRA.isOwner and HRA.MakeHouse(HRA.house)
    if h then
        h.muted = not h.muted or nil
        HRA.Refresh()
    end
end

-- Every owner edit goes to the group right away.
local function Commit(h, target, e)
    h.mine = true
    h.owner = HRA.houseOwner
    -- two edits in the same second still need to tell apart on the wire
    e.ts = math.max(GetServerTime(), (e.ts or 0) + 1)
    HRA.PutEntry(h, target, e)
    HRA.SendEntry(HRA.house, target)
    HRA.Refresh()
end

-- The owner changing one field of a room or of the default: key "ambience" or
-- "music", value a list of file ids. Nil or an empty list clears it.
function HRA.EditEntry(target, key, value)
    local h = HRA.MakeHouse(HRA.house)
    local e = HRA.GetEntry(h, target) or {}
    if target ~= "H" and target ~= HRA.YARD and not e.n then
        local top = 0
        for _, room in pairs(h.rooms) do
            top = math.max(top, room.n or 0)
        end
        e.n = top + 1
    end
    if value and #value == 0 then
        value = nil
    end
    e[key] = value
    Commit(h, target, e)
end

-- A room removed in the layout editor loses its sounds, since the game
-- hands its GUID to the next room built. The remove event doesn't say which
-- room, but the editor has you select it first, so it's the last one picked.
local picked

function HRA.OnLayoutEvent(event, hasSelection)
    if event == "HOUSING_LAYOUT_ROOM_SELECTION_CHANGED" then
        if hasSelection then
            picked = C_HousingLayout.GetSelectedRoom()
        end
        return
    end
    local h = HRA.isOwner and picked and HRA.GetHouse(HRA.house)
    local e = h and h.rooms[picked]
    if e then
        Commit(h, picked, { n = e.n, ts = e.ts })
    end
    if HRA.isOwner and picked and HRA.GetMine(picked) then
        HRA.EditMine(picked, "ambience", nil)
        HRA.EditMine(picked, "music", nil)
    end
    picked = nil
end

-- The game gives no room for a step or two in the doorway between rooms, so
-- the last room holds until the next one shows up.
local function Tick()
    local room = inYard and HRA.YARD or C_HousingLayout.GetRoomPlayerIsIn()
    if room and room ~= HRA.room then
        HRA.room = room
        HRA.Refresh()
    end
    HRA.TickSounds()
end

function HRA.OnHousing()
    return C_Housing.IsInsideHouse() or C_Housing.IsInsidePlot()
end

-- IsInsideOwnedHouse is for indoors only, out in the yard it's the plot
local function OwnsHere()
    if inYard then
        return C_Housing.IsInsideOwnedPlot()
    end
    return C_Housing.IsInsideOwnedHouse()
end

-- The game can say no at the door and yes a moment later, and your own songs
-- only play once it's yes. Says whether that changed.
local function CheckOwner()
    local was = HRA.isOwner
    HRA.isOwner = OwnsHere()
    return HRA.isOwner ~= was
end

-- PLAYER_ENTERING_WORLD, ZONE_CHANGED_NEW_AREA and the plot events, which
-- fire on each step on or off a plot and through the front door. The house
-- key comes later with CURRENT_HOUSE_INFO_RECIEVED, up to a few seconds after
-- a reload.
function HRA.CheckHouse()
    if HRA.OnHousing() then
        inYard = not C_Housing.IsInsideHouse()
        if HRA.house and CheckOwner() then
            HRA.Refresh()
        end
        if not ticker then
            ticker = C_Timer.NewTicker(TICK, Tick)
            grouped = IsInGroup()
            HRA.events:RegisterEvent("GROUP_ROSTER_UPDATE")
            HRA.events:RegisterEvent("HOUSING_LAYOUT_ROOM_SELECTION_CHANGED")
            HRA.events:RegisterEvent("HOUSING_LAYOUT_ROOM_REMOVED")
        end
        C_Housing.RequestCurrentHouseInfo()
        return
    end
    if ticker then
        ticker:Cancel()
        ticker = nil
        HRA.events:UnregisterEvent("GROUP_ROSTER_UPDATE")
        HRA.events:UnregisterEvent("HOUSING_LAYOUT_ROOM_SELECTION_CHANGED")
        HRA.events:UnregisterEvent("HOUSING_LAYOUT_ROOM_REMOVED")
        HRA.house, HRA.houseOwner, HRA.isOwner, HRA.room = nil, nil, false, nil
        inYard = false
        HRA.Preview(nil)
        HRA.Refresh()
    end
end

-- Blizzard's spelling. It fires two or three times a visit, sometimes a
-- moment before ZONE_CHANGED_NEW_AREA, so it counts once per house. Off the
-- plot it still names the last house, so it only counts in a house or a yard.
-- houseGUID in the info is a per session handle, but the neighborhood and
-- plot stay the same for everybody.
function HRA.OnHouseInfo(info)
    if not HRA.OnHousing() then
        return
    end
    if not ticker then
        HRA.CheckHouse()
    end
    if not (info.neighborhoodGUID and info.plotID) then
        return
    end
    local key = info.neighborhoodGUID .. ":" .. info.plotID
    if key == HRA.house then
        if CheckOwner() then
            HRA.Refresh()
        end
        return
    end
    HRA.house = key
    HRA.houseOwner = info.ownerName
    CheckOwner()
    local h = HRA.GetHouse(key)
    if h then
        h.owner = info.ownerName or h.owner
    end
    HRA.RequestHouse(key)
    HRA.Refresh()
end

-- Joining a group inside a house asks it for the sounds, the same as walking in.
function HRA.OnRosterUpdate()
    local now = IsInGroup()
    if now and not grouped and HRA.house then
        HRA.RequestHouse(HRA.house)
    end
    grouped = now
end
