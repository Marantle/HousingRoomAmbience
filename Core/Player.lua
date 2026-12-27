local _, HRA = ...

-- Music goes through PlayMusic, which keeps playing when you alt-tab with
-- background sound off, where PlaySoundFile dies (seen in game 2026-11-03). It
-- loops one file and never says when it's done, so the playlist moves on by the
-- length from the list. Stopped, previewing or in a silent room, PlayMusic holds
-- the game's silent track so the housing music stays out. Ambience and previews
-- go through PlaySoundFile, whose handle C_Sound.IsPlaying can ask about.

local FADE_MS = 1500

-- The house ticker runs every half second, so a loop restarts up to that much
-- before its end and the old copy fades out under the new one.
local OVERLAP = 0.6

-- PlayMusic starts a track over by itself at the end, lengths are rounded up and
-- the ticker runs every half second, so the next track comes in this early.
local END_EARLY = 1

-- A slot is one sound at a time on one channel. A room's ambience sounds all
-- play together, each in a slot of its own, keyed by file.
local layers = {}
local ambience -- the files of those in the owner's order, nil for none
local preview = {}

local track = {}

-- The API won't say how long a file is. A loop gets timed the first time
-- through and restarts a little early after that. Per session only, since a
-- sound device dropping out mid play would leave a wrong length behind.
local lengths = {}

local playlist = { order = {}, pos = 0 }
local paused = false -- the picker is playing something over the room
local stopped = false -- the strip's stop button, music only, for this session
local musicOurs = false -- PlayMusic has something of ours on

-- One chat line per session and channel the first time a sound of ours starts
-- while the player has that channel off, so a quiet house doesn't look broken.
local warned = {}

local function WarnIfMuted(channel)
    if warned[channel] then
        return
    end
    if
        not GetCVarBool("Sound_EnableAllSound")
        or not GetCVarBool("Sound_Enable" .. channel)
        or tonumber(GetCVar("Sound_" .. channel .. "Volume")) == 0
    then
        warned[channel] = true
        HRA.Print(HRA.L["MUTED_" .. channel:upper()])
    end
end

local function Start(slot)
    local willPlay, handle = PlaySoundFile(HRA.SoundFile(slot.file), slot.channel)
    -- nil when the client refuses (channel off), so nothing keeps asking
    slot.handle = willPlay and handle or nil
    slot.started = GetTime()
end

local function Halt(slot)
    if slot.handle then
        StopSound(slot.handle, FADE_MS)
        slot.handle = nil
    end
end

local function Loop(slot)
    if not slot.handle then
        return
    end
    local len = lengths[slot.file]
    local played = GetTime() - slot.started
    if len then
        if played >= len - OVERLAP then
            StopSound(slot.handle, OVERLAP * 1000)
            Start(slot)
        end
    elseif not C_Sound.IsPlaying(slot.handle) then
        -- under a second means it got cut off rather than ran out
        if played > 1 then
            lengths[slot.file] = played
        end
        Start(slot)
    end
end

local function EachLayer(func)
    for _, slot in pairs(layers) do
        func(slot)
    end
end

local channelWatch = CreateFrame("Frame")

-- only listening while there's something to put back
local function Watch()
    if musicOurs or ambience then
        channelWatch:RegisterEvent("CVAR_UPDATE")
    else
        channelWatch:UnregisterEvent("CVAR_UPDATE")
    end
end

local function CurrentTrack()
    local ids = playlist.ids
    return ids and ids[playlist.order[playlist.pos]]
end

local function PlayTrack()
    local file = CurrentTrack()
    track.started = nil
    if playlist.ids or paused then
        musicOurs = true
        if paused or stopped or file == HRA.SILENCE then
            PlayMusic(HRA.SILENCE)
        else
            PlayMusic(HRA.SoundFile(file))
            -- a song of your own with no length repeats until it's skipped
            track.length = HRA.MusicLength(file)
            track.started = track.length and GetTime()
            WarnIfMuted("Music")
        end
    elseif musicOurs then
        musicOurs = false
        StopMusic()
    end
    HRA.RefreshStrip()
    HRA.RefreshRoomWindow()
end

-- One of your own songs got a new length, and the one playing goes by it.
function HRA.MySongRetimed(file)
    if CurrentTrack() == file then
        PlayTrack()
    end
end

-- Fisher-Yates over 1..n, with first moved to the front so switching shuffle
-- on doesn't cut off the track that's playing.
local function Shuffled(n, first)
    local order = {}
    for i = 1, n do
        order[i] = i
    end
    for i = n, 2, -1 do
        local j = math.random(i)
        order[i], order[j] = order[j], order[i]
    end
    for i, v in ipairs(order) do
        if v == first then
            order[1], order[i] = order[i], order[1]
            break
        end
    end
    return order
end

local function BuildOrder(first)
    local n = #playlist.ids
    if HousingRoomAmbienceDB.settings.shuffle then
        playlist.order = Shuffled(n, first)
    else
        playlist.order = {}
        for i = 1, n do
            playlist.order[i] = i
        end
    end
end

-- A saved or shared list can still hold a track that's gone from the music list,
-- which the game can't play, or a file of your own that's gone. With none left the
-- housing music stays on.
local function Playable(ids)
    local kept = {}
    for _, id in ipairs(ids) do
        if type(id) == "string" and HRA.MySongPlays(id) or type(id) == "number" and HRA.MusicLength(id) then
            kept[#kept + 1] = id
        end
    end
    return kept[1] and kept
end

local function SetPlaylist(ids)
    ids = ids and Playable(ids)
    local key = ids and table.concat(ids, ",")
    if key == playlist.key then
        return
    end
    playlist.key = key
    playlist.ids = ids
    playlist.pos = 1
    if ids then
        BuildOrder(nil)
    end
    PlayTrack()
end

-- step is 1 for the next track, -1 for the one before. Going round the end of
-- a shuffled list deals a new order.
function HRA.SkipTrack(step)
    local ids = playlist.ids
    if not ids then
        return
    end
    local n = #ids
    local pos = playlist.pos + step
    if pos > n and HousingRoomAmbienceDB.settings.shuffle then
        BuildOrder(nil)
    end
    playlist.pos = (pos - 1) % n + 1
    PlayTrack()
end

function HRA.ToggleShuffle()
    local s = HousingRoomAmbienceDB.settings
    s.shuffle = not s.shuffle
    if playlist.ids then
        local playing = playlist.order[playlist.pos]
        BuildOrder(playing)
        -- unshuffled, the order is the list itself
        playlist.pos = s.shuffle and 1 or playing
    end
    HRA.RefreshStrip()
end

-- Stop and play on the strip. Only the music stops, since the ambience has
-- the speaker for that. The silent file stays on, so the zone's music doesn't
-- come back in the gap. A new room's playlist waits for play as well.
function HRA.ToggleMusic()
    stopped = not stopped
    PlayTrack()
end

-- A sound the new room has too plays on without a break.
local function SetAmbience(files)
    local keep = {}
    for _, file in ipairs(files or {}) do
        keep[file] = true
        if not layers[file] then
            layers[file] = { file = file, channel = "Ambience" }
            if not paused then
                Start(layers[file])
                WarnIfMuted("Ambience")
            end
        end
    end
    for file, slot in pairs(layers) do
        if not keep[file] then
            Halt(slot)
            layers[file] = nil
        end
    end
    ambience = files
end

-- The room's sounds after the mutes: a list of ambience and a list of tracks,
-- file ids or your own file names, nil for none. Called on every room change and
-- edit.
function HRA.SetSounds(ambienceIDs, trackIDs)
    SetAmbience(ambienceIDs)
    SetPlaylist(trackIDs)
    Watch()
    HRA.RefreshStrip()
end

-- From the house ticker. Keeps the loops going and moves the playlist on.
function HRA.TickSounds()
    if paused then
        Loop(preview)
        return
    end
    EachLayer(Loop)
    if track.started and GetTime() - track.started >= track.length - END_EARLY then
        HRA.SkipTrack(1)
    end
    HRA.RefreshStripTime()
end

-- How far into the track we are and its length, nothing while no track of ours
-- plays.
function HRA.TrackTime()
    if track.started then
        return GetTime() - track.started, track.length
    end
end

-- The picker playing a file for the owner to hear, kind "music" or
-- "ambience". The room goes quiet meanwhile and comes back with nil.
function HRA.Preview(id, kind)
    Halt(preview)
    preview.file = id
    preview.channel = kind == "music" and "Music" or "Ambience"
    if id then
        if not paused then
            paused = true
            EachLayer(Halt)
            PlayTrack()
        end
        Start(preview)
        return
    end
    if not paused then
        return
    end
    paused = false
    EachLayer(Start)
    PlayTrack()
end

-- A channel turned off and on again (Ctrl+M, Ctrl+S) has dropped our sound,
-- and a refused start left no handle for the ticker to watch. Music comes back
-- as the zone's own, so ours goes on again too.
local MUSIC_CVARS = { Sound_EnableMusic = true, Sound_EnableAllSound = true }
local AMBIENCE_CVARS = { Sound_EnableAmbience = true, Sound_EnableAllSound = true }

channelWatch:SetScript("OnEvent", function(_, _, cvar)
    if not (MUSIC_CVARS[cvar] or AMBIENCE_CVARS[cvar]) or not GetCVarBool(cvar) then
        return
    end
    if MUSIC_CVARS[cvar] and musicOurs then
        PlayTrack()
    end
    if not paused and AMBIENCE_CVARS[cvar] then
        EachLayer(Start)
    end
end)

-- What the strip shows, in the order it's returned.
function HRA.NowPlaying()
    local ids = playlist.ids
    return ambience, CurrentTrack(), playlist.pos, ids and #ids or 0, stopped
end
