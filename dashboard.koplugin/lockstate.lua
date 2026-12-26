-- What the lock screen shows and when that changes, without any drawing.
local LockState = {}

-- state: what Lock.state read (mood, line, accessories, adhkar); cap: the battery level when it is low.
function LockState.content(state, hour, cap)
    -- Anqa sleeps from 11 PM to 5 AM, whatever the day was.
    local mood = (hour >= 23 or hour < 5) and "sleepy" or state.mood
    local bubble = cap and "Charge me · " .. cap .. "%"
        or state.adhkar and "Don't forget your " .. state.adhkar .. " azkar" or nil
    local acc = state.accessories or {}
    return {
        mood = mood, line = state.line, accessories = acc, bubble = bubble,
        azkar = not cap and bubble ~= nil,
        key = table.concat({ mood, state.line, bubble or "", table.concat(acc, ",") }, "|"),
    }
end

-- The next time after now that the content can change: a full hour, or the azkar change (Fajr, Asr).
function LockState.boundary(now, azkar_change)
    local t = os.date("*t", now)
    return math.min(now + 3600 - t.min * 60 - t.sec, azkar_change)
end

-- powerd keeps the Kindle ready to sleep for about 10 s, so an alarm that is too close is lost.
function LockState.alarm(now, azkar_change)
    return math.max(LockState.boundary(now, azkar_change), now + 60)
end

-- azkar_change: the first azkar change after read_at.
function LockState.stale(read_at, now, azkar_change)
    return now < read_at or now >= LockState.boundary(read_at, azkar_change)
end

-- mgr is KOReader's WakeupMgr. One task of ours at a time: sleep can start again without a wake-up.
function LockState.arm(mgr, now, azkar_change, callback)
    mgr:removeTasks(nil, callback)
    mgr:addTask(LockState.alarm(now, azkar_change) - now, callback)
end

function LockState.disarm(mgr, callback)
    mgr:removeTasks(nil, callback)
    if #mgr._task_queue == 0 then mgr:unsetWakeupAlarm() end
end

return LockState
