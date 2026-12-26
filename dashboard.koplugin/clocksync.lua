-- Sets the clock from the internet: nothing else does it while the Amazon UI is off. Never turns Wi-Fi on.
local ClockSync = {}

local EVERY = 4 * 3600
local RETRY = 5 * 60

-- All times are seconds since boot: the clock itself may be wrong.
function ClockSync.due(now, ok_at, tried_at)
    if tried_at and now - tried_at < RETRY then return false end
    return not ok_at or now - ok_at >= EVERY
end

-- The steps of KOReader's own time sync, which blocks the screen and runs only from its menu.
local COMMAND = [[ntpdate pool.ntp.org >/dev/null 2>&1 && hwclock -u -w && { [ ! -x /usr/sbin/setdate ] ]]
    .. [[|| /usr/sbin/setdate "$(date +%s)" >/dev/null 2>&1; }]]

local ok_at, tried_at, running

-- Cheap when nothing is due, so it runs each minute and at each unlock. on_step runs after the clock jumped.
function ClockSync.check(on_step)
    local time = require("ui/time")
    local function uptime() return time.to_number(time.boottime_or_realtime_coarse()) end
    if running or not ClockSync.due(uptime(), ok_at, tried_at) then return end
    if not require("ui/network/manager"):isConnected() then return end
    running, tried_at = true, uptime()
    local offset = os.time() - uptime()
    require("background")(function()
        local res = os.execute(COMMAND)
        if res == 0 or res == true then return "ok" end
        return nil, "ntpdate failed"
    end, function(out, err)
        running = false
        local logger = require("logger")
        if out ~= "ok" then return logger.warn("dashboard: clock sync:", err) end
        ok_at = uptime()
        local step = os.time() - uptime() - offset
        logger.info("dashboard: clock synced, step", string.format("%.1f", step), "s")
        if math.abs(step) >= 1 then on_step() end
    end)
end

return ClockSync
