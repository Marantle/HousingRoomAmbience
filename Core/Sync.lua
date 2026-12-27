local _, HRA = ...

-- Two messages, on the group channel and the guild, whichever the player
-- has switched on:
--   R|<house>|<count>|<newest>
--   S|<house>|<entry>;<entry>;...
-- with an entry as <room, H or Y>,<ts>,<n>,<ambience>,<music>. The house and room
-- go without their "Housing-" front, every number is base 36, music ids are
-- joined by dots, and 0 stands for none. As many entries as fit go in one S,
-- since the game counts messages more than it counts bytes.
--
-- <ambience> only has room for one sound. The rest go at the end of <music> with
-- a + in front, where copies from before 0.14 skip them as unknown tracks.
--
-- A copy takes an entry whenver its ts is newer than the one it holds. An R
-- says how many entries the asker holds and the newest ts among them. A copy
-- that matches stays quiet. One that holds the same number up to that ts only
-- sends what came after. Anything else sends the whole house. The owner
-- answers at once and the rest after a random wait that ends early when
-- somebody else starts answering. Answers go back on the channel that asked,
-- to all of it, so one serves everybody who asked there.

local PREFIX = "HousingRoomAmb"
local GROUP_CHANNELS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local MAX_LINE = 255
local GUID_FRONT = "Housing-"
-- a ts further ahead of our clock than this is made up, and would lock the
-- room against every real change until then
local FUTURE_SLACK = 60
local ANSWER_WAIT = 2 -- seconds, plus up to SPREAD times that at random
-- A guild can hold dozens of copies, so they spread out over a longer wait
-- and the first answer has time to quiet the rest.
local SPREAD = { GUILD = 3 }
local ANSWER_AGAIN = 10 -- seconds before the same house gets answered twice
local ASK_AGAIN = 120 -- walking back into a house inside this asks nothing

function HRA.RegisterPrefix()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end

local function Settings()
    return HousingRoomAmbienceDB.settings
end

-- In a delve or LFR IsInGroup() is true but only INSTANCE_CHAT exists there.
local function GroupChannel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    elseif IsInRaid(LE_PARTY_CATEGORY_HOME) then
        return "RAID"
    elseif IsInGroup(LE_PARTY_CATEGORY_HOME) then
        return "PARTY"
    end
end

-- The channels the player shares on and can reach right now.
local function Channels()
    local s, list = Settings(), {}
    local group = s.shareGroup and GroupChannel()
    if group then
        list[1] = group
    end
    if s.shareGuild and IsInGuild() then
        list[#list + 1] = "GUILD"
    end
    return list
end

-- Whether a message that came in on channel counts, by the same switches.
local function Listening(channel)
    local s = Settings()
    if channel == "GUILD" then
        return s.shareGuild
    end
    return s.shareGroup and GROUP_CHANNELS[channel]
end

-- The server gives a prefix a burst of about ten messages and then one a
-- second, and drops what goes over. This keeps under it, so a big house
-- trickles out instead of losing its tail.
local TOKENS_MAX = 8
local PUMP = 0.2
local queue = {}
local tokens, lastPump = TOKENS_MAX, 0
local pump

-- One queue for both channels, since the server counts per prefix. A line for
-- a group we have since left is dropped.
local function Pump()
    local now = GetTime()
    tokens = math.min(TOKENS_MAX, tokens + (now - lastPump))
    lastPump = now
    if C_ChatInfo.InChatMessagingLockdown() then
        wipe(queue)
    end
    while tokens >= 1 and #queue > 0 do
        local item = table.remove(queue, 1)
        if item[2] == "GUILD" or item[2] == GroupChannel() then
            tokens = tokens - 1
            -- protected on a boss, and a pull can start between the lockdown
            -- check above and this send
            pcall(C_ChatInfo.SendAddonMessage, PREFIX, item[1], item[2])
        end
    end
    if #queue == 0 and pump then
        pump:Cancel()
        pump = nil
    end
end

local function Send(line, channel)
    if C_ChatInfo.InChatMessagingLockdown() then
        return
    end
    queue[#queue + 1] = { line, channel }
    Pump()
    if #queue > 0 and not pump then
        pump = C_Timer.NewTicker(PUMP, Pump)
    end
end

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

local function B36(n)
    if n == 0 then
        return "0"
    end
    local out = ""
    while n > 0 do
        local d = n % 36
        out = DIGITS:sub(d + 1, d + 1) .. out
        n = (n - d) / 36
    end
    return out
end

-- A whole number off the wire up to max, nil for anything else. Lowercase
-- only, so one value has one spelling.
local function Num(s, max)
    if not s or not s:find("^[0-9a-z]+$") or #s > 7 then
        return
    end
    local n = tonumber(s, 36)
    if n <= max then
        return n
    end
end

-- "Housing-4-1-4565-1888:5" goes out as "4-1-4565-1888:5". What comes after
-- the front can be any run of letters, digits and dashes.
local function Short(guid)
    return guid:sub(#GUID_FRONT + 1)
end

local function Long(s, tail)
    if s and #s <= 60 and s:find("^[%w%-]+" .. tail .. "$") then
        return GUID_FRONT .. s
    end
end

local function EntryText(target, e)
    local music = "0"
    if e.music then
        local ids = {}
        for i, id in ipairs(e.music) do
            ids[i] = B36(id)
        end
        music = table.concat(ids, ".")
    end
    local first = e.ambience and e.ambience[1] or 0
    for i = 2, #(e.ambience or {}) do
        music = music .. ".+" .. B36(e.ambience[i])
    end
    local room = (target == "H" or target == HRA.YARD) and target or Short(target)
    return table.concat({ room, B36(e.ts), B36(e.n or 0), B36(first), music }, ",")
end

-- Packs the entries of one house into as few S lines as they fit in, sent
-- on each of channels.
local function SendEntries(key, list, channels)
    local head = "S|" .. Short(key) .. "|"
    local lines, line = {}, nil
    for _, item in ipairs(list) do
        local text = EntryText(item[1], item[2])
        if line and #line + 1 + #text <= MAX_LINE then
            line = line .. ";" .. text
        else
            lines[#lines + 1] = line
            line = head .. text
        end
    end
    lines[#lines + 1] = line
    for _, channel in ipairs(channels) do
        for _, l in ipairs(lines) do
            Send(l, channel)
        end
    end
end

local function Sharable(key)
    return not HRA.IsBlocked(key) and key:sub(1, #GUID_FRONT) == GUID_FRONT
end

function HRA.SendEntry(key, target)
    local h = HRA.GetHouse(key)
    local e = h and HRA.GetEntry(h, target)
    if e and Sharable(key) then
        SendEntries(key, { { target, e } }, Channels())
    end
end

-- Every entry of a house as { target, entry }, the default first.
local function Entries(h)
    local list = {}
    if h and h.default then
        list[1] = { "H", h.default }
    end
    for target, e in pairs(h and h.rooms or {}) do
        list[#list + 1] = { target, e }
    end
    return list
end

-- How many ambience sounds an entry has past its first.
local function Extra(e)
    return e.ambience and #e.ambience - 1 or 0
end

-- How many entries a copy holds and its newest ts. Two copies with the same
-- pair are taken to be the same. upTo counts only the entries at or before it.
-- Extra sounds are counted as well, or a copy that got a room from a version
-- before 0.14, which drops them, would never learn they're missing.
local function Digest(h, upTo)
    local count, newest = 0, 0
    for _, item in ipairs(Entries(h)) do
        local ts = item[2].ts
        if not upTo or ts <= upTo then
            count = count + 1 + Extra(item[2])
            newest = math.max(newest, ts)
        end
    end
    return count, newest
end

-- The last R sent, the answer held back and the last answer sent, each per
-- house and channel, since the group and the guild are different people. A
-- channel that just came into play (a switch turned on, a group joined) has
-- no ask on record yet, so it gets asked however recently the other was.
local asked, pending, answered = {}, {}, {}

local function Slot(key, channel)
    return key .. "#" .. channel
end

local function Recently(times, slot, wait)
    return times[slot] and GetTime() - times[slot] < wait
end

function HRA.RequestHouse(key)
    if not Sharable(key) then
        return
    end
    local count, newest = Digest(HRA.GetHouse(key))
    local line = string.format("R|%s|%s|%s", Short(key), B36(count), B36(newest))
    for _, channel in ipairs(Channels()) do
        local slot = Slot(key, channel)
        if not Recently(asked, slot, ASK_AGAIN) then
            asked[slot] = GetTime()
            Send(line, channel)
        end
    end
end

-- A share switch flipped in Settings. One just turned on asks for the house
-- we stand in straight away.
function HRA.ShareChanged()
    if HRA.house then
        HRA.RequestHouse(HRA.house)
    end
    HRA.RefreshSettings()
end

-- What the asker lacks. With the same number of entries up to their newest,
-- only the ones after it, otherwise the lot.
local function Missing(h, theirCount, theirNewest)
    local all = Entries(h)
    if Digest(h, theirNewest) ~= theirCount then
        return all
    end
    local newer = {}
    for _, item in ipairs(all) do
        if item[2].ts > theirNewest then
            newer[#newer + 1] = item
        end
    end
    return newer
end

local function Answer(key, theirCount, theirNewest, channel)
    local h = HRA.GetHouse(key)
    local slot = Slot(key, channel)
    if not h or Recently(answered, slot, ANSWER_AGAIN) then
        return
    end
    local list = Missing(h, theirCount, theirNewest)
    if #list > 0 then
        answered[slot] = GetTime()
        SendEntries(key, list, { channel })
    end
end

local function OnRequest(key, theirCount, theirNewest, channel)
    local h = HRA.GetHouse(key)
    local count, newest = Digest(h)
    if count == theirCount and newest == theirNewest then
        return
    end
    if theirNewest > newest then
        HRA.RequestHouse(key)
    end
    -- we hold no newer entries and no more of them
    local slot = Slot(key, channel)
    if (newest <= theirNewest and count <= theirCount) or pending[slot] or not Sharable(key) then
        return
    end
    if h.mine then
        Answer(key, theirCount, theirNewest, channel)
        return
    end
    local wait = ANSWER_WAIT * (1 + (SPREAD[channel] or 1) * math.random())
    pending[slot] = C_Timer.NewTimer(wait, function()
        pending[slot] = nil
        Answer(key, theirCount, theirNewest, channel)
    end)
end

-- only ids from our own lists, see Find in Sounds.lua
local function ReadMusic(s)
    if s == "0" then
        return
    end
    local ids = {}
    for part in s:gmatch("[^.]+") do
        local id = Num(part, 2 ^ 31)
        if HRA.MusicPath(id) and #ids < HRA.MAX_TRACKS then
            ids[#ids + 1] = id
        end
    end
    return #ids > 0 and ids or nil
end

local function ReadAmbience(first, music)
    local ids = {}
    local function Take(id)
        if HRA.AmbiencePath(id) and #ids < HRA.MAX_AMBIENCE then
            ids[#ids + 1] = id
        end
    end
    Take(first)
    for part in music:gmatch("%+(%w+)") do
        Take(Num(part, 2 ^ 31))
    end
    return ids[1] and ids or nil
end

local function ReadEntry(text)
    local room, ts, n, ambience, music = text:match("^([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)$")
    -- 0.9 copies read Y as a room called Housing-Y and send it back as Y,
    -- so they pass the yard on without knowing it
    local target = (room == "H" or room == HRA.YARD) and room or Long(room, "")
    ts, n, ambience = Num(ts, 2 ^ 31), Num(n, 9999), Num(ambience, 2 ^ 31)
    if not (target and ts and n and ambience) or ts > GetServerTime() + FUTURE_SLACK then
        return
    end
    return target,
        {
            ts = ts,
            n = target ~= "H" and n > 0 and n or nil,
            ambience = ReadAmbience(ambience, music),
            music = ReadMusic(music),
        }
end

-- The same ts with more sounds is the whole of an entry we got cut short.
local function Newer(e, held)
    return e.ts > held.ts or e.ts == held.ts and Extra(e) > Extra(held)
end

local function OnEntries(key, body, channel)
    -- somebody is answering there, so ours can stay in
    local slot = Slot(key, channel)
    if pending[slot] then
        pending[slot]:Cancel()
        pending[slot] = nil
    end
    local changed
    for text in body:gmatch("[^;]+") do
        local target, e = ReadEntry(text)
        if target then
            local h = HRA.GetHouse(key)
            local held = h and HRA.GetEntry(h, target)
            -- Our own house only takes rooms it has lost, after a reinstall
            -- say. Everything else it holds is the truth.
            if not held or not h.mine and Newer(e, held) then
                HRA.PutEntry(h or HRA.MakeHouse(key), target, e)
                changed = true
            end
        end
    end
    if changed and key == HRA.house then
        HRA.Refresh()
    end
end

function HRA.OnAddonMessage(prefix, text, channel, sender)
    -- In a fight the game can hand these over as secret values, and even
    -- comparing one is an error. Nothing here matters in a fight anyway.
    if issecretvalue(prefix) or issecretvalue(text) or issecretvalue(channel) or issecretvalue(sender) then
        return
    end
    if prefix ~= PREFIX or not Listening(channel) then
        return
    end
    -- the realm drops off only for our own, so a namesake elsewhere still counts
    if Ambiguate(sender, "none") == UnitName("player") then
        return
    end
    local kind, house, a, b = text:match("^(%a)|([^|]+)|([^|]+)|?([^|]*)$")
    local key = Long(house, ":%d+")
    if not key or HRA.IsBlocked(key) then
        return
    end
    if kind == "S" and b == "" then
        OnEntries(key, a, channel)
    elseif kind == "R" then
        local count, newest = Num(a, 9999), Num(b, 2 ^ 31)
        if count and newest then
            OnRequest(key, count, newest, channel)
        end
    end
end
