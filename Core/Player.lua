local _, HRA = ...

-- Everything plays through PlaySoundFile, music included, since PlayMusic
-- loops one file forever and never says when it's done. A track on the Music
-- channel hands back a handle that C_Sound.IsPlaying can ask about, which is
-- how the playlist knows to move on. The housing music would play on top of
-- it, so while a playlist runs PlayMusic holds the game's silent track instead.

local FADE_MS = 1500

-- The house ticker runs every half second, so a loop restarts up to that much
-- before its end and the old copy fades out under the new one.
local OVERLAP = 0.6

-- A slot is one sound at a time on one channel.
local ambience = { channel = "Ambience" }
local track = { channel = "Music" }
local preview = {}

-- The API won't say how long a file is. A loop gets timed the first time
-- through and restarts a little early after that. Per session only, since a
-- sound device dropping out mid play would leave a wrong length behind.
local lengths = {}

local playlist = { order = {}, pos = 0 }
local paused = false -- the picker is playing something over the room
local stopped = false -- the strip's stop button, music only, for this session
local holding = false -- PlayMusic has the silent file on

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
    local willPlay, handle = PlaySoundFile(slot.file, slot.channel)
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

local channelWatch = CreateFrame("Frame")

local function Hold(on)
    if on == holding then
        return
    end
    holding = on
    if on then
        PlayMusic(HRA.SILENCE)
    else
        StopMusic()
    end
end

-- only listening while there's something to put back
local function Watch()
    if holding or ambience.file then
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
    Halt(track)
    track.file = CurrentTrack()
    -- a silent room is the held silence alone, with nothing on top
    if track.file and track.file ~= HRA.SILENCE and not paused and not stopped then
        Start(track)
        WarnIfMuted("Music")
    end
    HRA.RefreshStrip()
    HRA.RefreshRoomWindow()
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

local function SetPlaylist(ids)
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
    Hold(ids ~= nil or paused)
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

-- The room's sounds after the mutes: an ambience file id and a list of music
-- file ids, nil for none. Called on every room change and edit.
function HRA.SetSounds(ambienceID, trackIDs)
    if ambienceID ~= ambience.file then
        Halt(ambience)
        ambience.file = ambienceID
        if ambienceID and not paused then
            Start(ambience)
            WarnIfMuted("Ambience")
        end
    end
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
    Loop(ambience)
    if track.handle and not C_Sound.IsPlaying(track.handle) then
        -- Tabbed out with background sound off, a track dies as soon as it
        -- starts. Moving on from that runs through the whole list, so the same
        -- track tries again until it holds.
        if GetTime() - track.started < 1 then
            Halt(track)
            Start(track)
        else
            HRA.SkipTrack(1)
        end
    end
end

-- The picker playing a file for the owner to hear, kind "music" or
-- "ambience". The room goes quiet meanwhile and comes back with nil.
function HRA.Preview(id, kind)
    Halt(preview)
    preview.file = id
    preview.channel = kind == "music" and "Music" or "Ambience"
    if id then
        paused = true
        Halt(ambience)
        Halt(track)
        Hold(true)
        Start(preview)
        return
    end
    if not paused then
        return
    end
    paused = false
    Hold(playlist.ids ~= nil)
    if ambience.file then
        Start(ambience)
    end
    if track.file and not stopped then
        Start(track)
    end
end

-- A channel turned off and on again (Ctrl+M, Ctrl+S) has dropped our sound,
-- and a refused start left no handle for the ticker to watch. Music comes back
-- as the zone's own, so the silent file goes on again too.
local MUSIC_CVARS = { Sound_EnableMusic = true, Sound_EnableAllSound = true }
local AMBIENCE_CVARS = { Sound_EnableAmbience = true, Sound_EnableAllSound = true }

channelWatch:SetScript("OnEvent", function(_, _, cvar)
    if not (MUSIC_CVARS[cvar] or AMBIENCE_CVARS[cvar]) or not GetCVarBool(cvar) then
        return
    end
    if MUSIC_CVARS[cvar] and holding then
        holding = false
        Hold(true)
    end
    if paused then
        return
    end
    if MUSIC_CVARS[cvar] and track.file and not stopped then
        Start(track)
    end
    if AMBIENCE_CVARS[cvar] and ambience.file then
        Start(ambience)
    end
end)

-- What the strip shows, in the order it's returned.
function HRA.NowPlaying()
    local ids = playlist.ids
    return ambience.file, track.file, playlist.pos, ids and #ids or 0, stopped
end
