local _, HRA = ...

-- A room plays up to this many tracks.
HRA.MAX_TRACKS = 12
-- and this many ambience sounds at once
HRA.MAX_AMBIENCE = 3

-- music/midnight/silent_4m, four minutes of the game's own silence. It holds
-- the housing music quiet under our tracks, and a list of just this one is a
-- room picked to be silent. A room with no list leaves the game's music on.
HRA.SILENCE = 7681216

-- Loops worth having one click away, above the search in the ambience picker.
-- The room window's grid shows the first twelve. Only the file id is saved
-- and sent, so the order and names are free to change.
HRA.QUICK_AMBIENCE = {
    { id = 565519, key = "AMB_FIREPLACE" },
    { id = 537422, key = "AMB_TAVERN" },
    { id = 537423, key = "AMB_TAVERN_BUSY" },
    { id = 537378, key = "AMB_LIBRARY" },
    { id = 537398, key = "AMB_ARCANE_LIBRARY" },
    { id = 537376, key = "AMB_GREAT_HALL" },
    { id = 538983, key = "AMB_RAIN_LIGHT" },
    { id = 538982, key = "AMB_RAIN_HEAVY" },
    { id = 2182419, key = "AMB_THUNDERSTORM" },
    { id = 565790, key = "AMB_FOUNTAIN" },
    { id = 538974, key = "AMB_RIVER" },
    { id = 538994, key = "AMB_FOREST_NIGHT" },
    { id = 537374, key = "AMB_DINING_ROOM" },
    { id = 537377, key = "AMB_GUEST_ROOMS" },
    { id = 538985, key = "AMB_SNOW" },
    { id = 538977, key = "AMB_OCEAN" },
    { id = 537332, key = "AMB_BLACKSMITH" },
    { id = 537372, key = "AMB_STABLES" },
    { id = 537356, key = "AMB_CRYPT" },
    { id = 537350, key = "AMB_SEWERS" },
    { id = 537340, key = "AMB_CAVE" },
    { id = 539131, key = "AMB_FOREST_DAY" },
    { id = 539048, key = "AMB_BEACH" },
    { id = 537411, key = "AMB_CITY_DAY" },
    { id = 537413, key = "AMB_CITY_NIGHT" },
    { id = 539123, key = "AMB_FAIRE" },
}

local quickKeys = {}
for _, pick in ipairs(HRA.QUICK_AMBIENCE) do
    quickKeys[pick.id] = pick.key
end

-- What pattern finds on an id's line, nil when it isn't in the list. This is also
-- the check on every id off the wire, so nobody can make a visitor play some other
-- file of the game.
local function Find(list, id, pattern)
    if type(id) ~= "number" then
        return
    end
    local _, stop = list:find("\n" .. id .. ";", 1, true)
    if stop then
        return list:match(pattern, stop + 1)
    end
end

function HRA.MusicPath(id)
    return Find(HRA.MUSIC_LIST, id, "^%d*;([^\n]+)")
end

-- A track's length in whole seconds, nil for an id that isn't in the list. A
-- song of your own can be without one.
function HRA.MusicLength(id)
    if type(id) == "string" then
        local song = HRA.MySong(id)
        return song and song.length
    end
    local seconds = Find(HRA.MUSIC_LIST, id, "^(%d+);")
    return tonumber(seconds)
end

-- 200 reads as 3:20.
function HRA.SongTime(seconds)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

function HRA.AmbiencePath(id)
    return Find(HRA.AMBIENCE_LIST, id, "^[^\n]+")
end

-- "ambience/zoneambience/amb_dornogal_day_5658213" reads as "dornogal day".
-- The newer files carry their own id at the end and an amb_ or go_ in front,
-- neither of which means anything to a player.
local function Tidy(path)
    local name = path:match("[^/]+$")
    name = name:gsub("_%d%d%d%d%d+$", ""):gsub("^amb_", ""):gsub("^go_", ""):gsub("_", " ")
    return name
end

-- What a strip or a button calls a sound. A quick pick goes by its own name,
-- anything else by the tail of its path. A song of yours that's gone is red.
function HRA.SoundName(id)
    if type(id) == "string" then
        local name = HRA.MySongName(id)
        return HRA.MySongMissing(id) and string.format(HRA.L["MY_MISSING_X"], name) or name
    elseif id == HRA.SILENCE then
        return HRA.L["SILENCE"]
    elseif quickKeys[id] then
        return HRA.L[quickKeys[id]]
    end
    local path = HRA.MusicPath(id) or HRA.AmbiencePath(id)
    return path and Tidy(path) or tostring(id)
end

function HRA.SoundNames(ids)
    local names = {}
    for i, id in ipairs(ids) do
        names[i] = HRA.SoundName(id)
    end
    return table.concat(names, ", ")
end
