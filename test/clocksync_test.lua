-- Run from the repo root: TZ=America/Chicago luajit test/clocksync_test.lua
package.path = "dashboard.koplugin/?.lua;" .. package.path

local fails = 0
local function eq(name, got, want)
    local ok = got == want
    print((ok and "ok   " or "FAIL ") .. name .. ": got " .. tostring(got) .. (ok and "" or ", want " .. tostring(want)))
    if not ok then fails = fails + 1 end
end

local ClockSync = require("clocksync")

-- Seconds since boot: now, last success, last try.
eq("first time", ClockSync.due(100), true)
eq("4 min after a failure", ClockSync.due(340, nil, 100), false)
eq("5 min after a failure", ClockSync.due(400, nil, 100), true)
eq("3 h after a success", ClockSync.due(10900, 100, 100), false)
eq("4 h after a success", ClockSync.due(14500, 100, 100), true)
eq("failure after an old success: 5 min", ClockSync.due(14700, 100, 14500), false)
eq("retry after an old success", ClockSync.due(14800, 100, 14500), true)

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
