-- Framework adoption: RLU delegates events/timers to RGX-Framework, keeps
-- stable callback IDs and coalesces delayed reputation scans.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local value = file:read("*a")
    file:close()
    return value
end

local function check(cond, msg)
    if not cond then error("CHECK FAILED: " .. msg, 2) end
end

local coreSource = read("core/core.lua")
local repSource = read("modules/Reputation/Reputation.lua")
check(not coreSource:find("RLU.eventFrame", 1, true), "consumer-owned event frame is gone")
check(not coreSource:find("RLU.timerFrame", 1, true), "consumer-owned timer frame is gone")
check(not coreSource:find("C_Timer", 1, true), "core has no raw C_Timer")
check(not repSource:find("C_Timer", 1, true), "reputation scans use the framework timer owner")

local events, timers = {}, {}
local RGX = {}
function RGX:RegisterEvent(event, callback, id)
    events[event] = events[event] or {}
    events[event][id] = callback
    return id
end
function RGX:UnregisterEvent(event, id)
    if events[event] then
        events[event][id] = nil
        if not next(events[event]) then events[event] = nil end
    end
    return true
end
function RGX:FireEvent(event, ...)
    for _, callback in pairs(events[event] or {}) do
        pcall(callback, event, ...)
    end
end
function RGX:After(duration, callback)
    local timer = { duration = duration, callback = callback, active = true }
    timers[#timers + 1] = timer
    return timer
end
function RGX:Every(duration, callback)
    local timer = { duration = duration, callback = callback, active = true, repeating = true }
    timers[#timers + 1] = timer
    return timer
end
function RGX:CancelTimer(timer)
    if timer then timer.active = false end
    return true
end
_G.RGXFramework = RGX

assert(loadfile("core/core.lua"))("ReputationLevelUp")
local RLU = assert(_G.RLU, "RLU core did not load")

local seen
RLU:RegisterEvent("RLU_TEST", function(event, value) seen = { event, value } end, "test")
RLU:FireEvent("RLU_TEST", 42)
check(seen and seen[1] == "RLU_TEST" and seen[2] == 42, "event name and payload are preserved")
RLU:UnregisterEvent("RLU_TEST", "test")
seen = nil
RLU:FireEvent("RLU_TEST", 43)
check(seen == nil, "unregistered callback no longer fires")

local reached = false
RLU:RegisterEvent("RLU_FAILURE", function() error("expected failure") end, "bad")
RLU:RegisterEvent("RLU_FAILURE", function() reached = true end, "good")
RLU:FireEvent("RLU_FAILURE")
check(reached, "a failing callback cannot block the remaining callbacks")
RLU:UnregisterEvent("RLU_FAILURE", "bad")
RLU:UnregisterEvent("RLU_FAILURE", "good")

_G.wipe = function(t)
    for k in pairs(t) do t[k] = nil end
    return t
end

local standing = 10
C_Reputation = {
    GetNumFactions = function() return 1 end,
    GetFactionDataByIndex = function()
        return { factionID = 100, name = "Test Faction", reaction = standing }
    end,
}
RLU.db = { profile = { enabled = true } }
RLU.GetEffectiveAssignment = function() return { enabled = false } end
local played = 0
_G.PlaySoundFile = function() played = played + 1 end

assert(loadfile("modules/Reputation/Reputation.lua"))()
local Reputation = assert(RLU.Modules.reputation, "reputation module did not register")
Reputation:Init()
check(events.UPDATE_FACTION and events.PLAYER_ENTERING_WORLD, "reputation events register through the framework")
check(Reputation.cache["100"] and Reputation.cache["100"].standing == 10, "initial scan seeds the cache")

Reputation:OnUpdateFaction()
Reputation:OnUpdateFaction()
check(#timers == 1, "burst faction updates coalesce into one delayed scan")
standing = 25
timers[1].callback()
check(Reputation.pendingScan == false, "the delayed scan clears its pending flag")
check(Reputation.cache["100"].standing == 25, "the delayed scan records the new standing")
check(played == 0, "disabled assignments never play a sound")

RLU.db.profile.enabled = false
Reputation:OnUpdateFaction()
check(#timers == 1, "disabled reputation handling does not queue scans")

print("FRAMEWORK ADOPTION OK events, failure isolation, coalesced scans, disable guard")
