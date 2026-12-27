local _, HRA = ...

-- The owner's own mp3 and ogg files. They sit in a ChamberlainMyMusic folder
-- next to ours, since addon managers empty this one on every update. Addons
-- can't list a folder, so the page in MusicTools packs a Songs.lua with them
-- and the last line of the .toc loads it. Most people have no such file and
-- the client skips the line.
--
-- A song goes by its file name, a string where the game's sounds are numbers.
-- The picks are HousingRoomAmbienceDB.mySounds[house][target], a target as in
-- HRA.GetEntry, each { ambience = { file, ... }, music = { ... } }. They sit apart from
-- the houses so nothing in Core/Sync.lua ever sees them.

local FOLDER = "Interface\\AddOns\\ChamberlainMyMusic\\"

-- Songs.lua is still there on the next login, so a list is only taken in once,
-- by its stamp. Else a song taken off the list would be back after a reload.
-- The page lists only what it packed, so the older songs stay. A list with
-- whole = true drops them.
--
-- With no Songs.lua the folder is gone. The names and picks stay for when it's
-- back, but until then there are no songs and the public sounds play.
local songs = {}

function HRA.LoadMySongs()
    local db = HousingRoomAmbienceDB
    db.mySongs = db.mySongs or {}
    db.mySounds = db.mySounds or {}
    local new = HRA.mySongList
    if not new then
        return
    end
    songs = db.mySongs
    if new.made == db.mySongsMade then
        return
    end
    db.mySongsMade = new.made
    local found = {}
    for _, song in ipairs(new) do
        local old = songs[song.file]
        found[song.file] = true
        songs[song.file] = {
            name = old and old.name or song.name,
            pack = song.pack or old and old.pack,
            length = old and old.typed or song.length or old and old.length,
            typed = old and old.typed, -- a length you set yourself
        }
    end
    if new.whole then
        for file in pairs(songs) do
            if not found[file] then
                songs[file] = nil
            end
        end
    end
end

function HRA.MySong(file)
    return songs[file]
end

-- An empty name keeps the old one. length is seconds or nil.
function HRA.SaveMySong(file, name, length)
    local song = songs[file]
    name = name:gsub("|", ""):match("^%s*(.-)%s*$")
    if name ~= "" then
        song.name = name
    end
    if length ~= song.length then
        song.length, song.typed = length, length
        HRA.MySongRetimed(file)
    end
    HRA.Refresh()
end

-- Off the list only. The file stays in the folder.
function HRA.RemoveMySong(file)
    songs[file] = nil
    HRA.Refresh()
end

-- "Deltarune - tvtime", or the name alone for a song in no pack. A file that isn't
-- on the list shows as itself.
function HRA.MySongName(file)
    local song = songs[file]
    if not song then
        return file
    end
    return song.pack and song.pack ~= "" and song.pack .. " - " .. song.name or song.name
end

function HRA.MySongList()
    local list = {}
    for file, song in pairs(songs) do
        list[#list + 1] = { file = file, name = HRA.MySongName(file), length = song.length }
    end
    table.sort(list, function(a, b)
        local x, y = a.name:lower(), b.name:lower()
        if x == y then
            return a.file < b.file
        end
        return x < y
    end)
    return list
end

-- What the game's play calls take for one of our ids.
function HRA.SoundFile(id)
    return type(id) == "string" and FOLDER .. id:gsub("/", "\\") or id
end

-- A file can be deleted and still be on the list. PlayMusic says yes to anything,
-- but PlaySoundFile refuses a file that isn't there, so each song is tried once
-- and stopped before it's heard. A refusal can also be the game tabbed out. Then
-- it refuses the silent track too, and the song is asked again after a while.
local ASK_AGAIN = 30
local there, gone, askAt = {}, {}, {}

local function Starts(id)
    local willPlay, handle = PlaySoundFile(HRA.SoundFile(id), "Master")
    if willPlay then
        StopSound(handle)
    end
    return willPlay
end

function HRA.MySongPlays(file)
    if not songs[file] or gone[file] then
        return false
    end
    if there[file] or not GetCVarBool("Sound_EnableAllSound") then
        return true
    end
    if askAt[file] and GetTime() < askAt[file] then
        return false
    end
    if Starts(file) then
        there[file] = true
        return true
    end
    if Starts(HRA.SILENCE) then
        gone[file] = true
        return false
    end
    if not askAt[file] then
        -- nothing else asks while you stay in the room, and once is enough
        C_Timer.After(ASK_AGAIN + 1, HRA.Refresh)
    end
    askAt[file] = GetTime() + ASK_AGAIN
    return false
end

-- Whether a sound is a song of yours that's gone, from the folder or the list. The
-- first ask tries the file, so a long list only asks for the rows on screen.
function HRA.MySongMissing(id)
    return type(id) == "string" and not HRA.MySongPlays(id) and (gone[id] or not songs[id])
end

-- Your picks for a room, the yard or the house, nil for none.
function HRA.GetMine(target)
    local picks = HousingRoomAmbienceDB.mySounds[HRA.house]
    return picks and picks[target]
end

-- key and value as in HRA.EditEntry, with file names.
function HRA.EditMine(target, key, value)
    local all = HousingRoomAmbienceDB.mySounds
    local picks = all[HRA.house] or {}
    local e = picks[target] or {}
    if value and #value == 0 then
        value = nil
    end
    e[key] = value
    picks[target] = next(e) and e or nil
    all[HRA.house] = next(picks) and picks or nil
    HRA.Refresh()
end

-- The files of a list that can play, nil when there are none.
local function Playing(files)
    local kept = {}
    for _, file in ipairs(files or {}) do
        if HRA.MySongPlays(file) then
            kept[#kept + 1] = file
        end
    end
    return kept[1] and kept
end

-- What of those plays right now. Only in your own house, and only with the
-- switch on in Settings. With it off you hear what visitors hear. A pick with
-- no song left steps aside for the public one.
function HRA.MySounds(target)
    if not (target and HRA.isOwner and HousingRoomAmbienceDB.settings.mySongs) then
        return
    end
    local e = HRA.GetMine(target)
    if not e then
        return
    end
    return Playing(e.ambience), Playing(e.music)
end
