-- Run from the repo root: TZ=America/Chicago luajit test/lockstate_test.lua
package.path = "dashboard.koplugin/?.lua;" .. package.path

local fails = 0
local function eq(name, got, want)
    local ok = got == want
    print((ok and "ok   " or "FAIL ") .. name .. ": got " .. tostring(got) .. (ok and "" or ", want " .. tostring(want)))
    if not ok then fails = fails + 1 end
end

local LockState = require("lockstate")
local function at(d, h, min, s) return os.time{ year = 2026, month = 11, day = d, hour = h, min = min or 0, sec = s or 0 } end
local function clock(t) return os.date("%d %H:%M:%S", t) end

-- What the lock screen shows.
local day = { mood = "love", line = "Goal met", accessories = { "scarf" }, adhkar = "evening" }
local c = LockState.content(day, 22)
eq("22:00 mood", c.mood, "love")
eq("22:00 bubble", c.bubble, "Don't forget your evening azkar")
eq("22:00 bubble opens the azkar", c.azkar, true)
eq("23:00 mood", LockState.content(day, 23).mood, "sleepy")
eq("04:00 mood", LockState.content(day, 4).mood, "sleepy")
eq("05:00 mood", LockState.content(day, 5).mood, "love")
local low = LockState.content(day, 12, 8)
eq("low battery bubble", low.bubble, "Charge me · 8%")
eq("low battery bubble opens nothing", low.azkar, false)
eq("no bubble when the azkar are done", LockState.content({ mood = "love", line = "Goal met" }, 12).bubble, nil)

-- The image is drawn again only when the key changes.
eq("same content, same key", LockState.content(day, 12).key == LockState.content(day, 13).key, true)
eq("night changes the key", LockState.content(day, 22).key == LockState.content(day, 23).key, false)
local morning = { mood = "love", line = "Goal met", accessories = { "scarf" }, adhkar = "morning" }
eq("other azkar change the key", LockState.content(day, 12).key == LockState.content(morning, 12).key, false)
local crown = { mood = "love", line = "Goal met", accessories = { "crown" }, adhkar = "evening" }
eq("other accessories change the key", LockState.content(day, 12).key == LockState.content(crown, 12).key, false)

-- The next change: the full hour, or Fajr / Asr when that is earlier.
eq("full hour first", clock(LockState.boundary(at(21, 13, 10), at(21, 14, 19))), "21 14:00:00")
eq("Asr first", clock(LockState.boundary(at(21, 14, 5), at(21, 14, 19))), "21 14:19:00")
eq("at a full hour: the next one", clock(LockState.boundary(at(21, 14), at(21, 14, 19))), "21 14:19:00")
eq("before midnight", clock(LockState.boundary(at(21, 23, 30), at(22, 5, 54))), "22 00:00:00")

-- The alarm is never less than a minute away: powerd stays in its last state before sleep for 10 s.
eq("alarm at the full hour", clock(LockState.alarm(at(21, 13, 10), at(21, 14, 19))), "21 14:00:00")
eq("full hour in 20 s: alarm in a minute", clock(LockState.alarm(at(21, 13, 59, 40), at(21, 14, 19))), "21 14:00:40")

-- Read again before sleep when a change passed since the last read.
eq("same hour: not stale", LockState.stale(at(21, 13, 10), at(21, 13, 59), at(21, 14, 19)), false)
eq("hour passed: stale", LockState.stale(at(21, 13, 10), at(21, 14, 0), at(21, 14, 19)), true)
eq("Asr passed: stale", LockState.stale(at(21, 14, 10), at(21, 14, 19), at(21, 14, 19)), true)
eq("clock set back: stale", LockState.stale(at(21, 13, 10), at(21, 13, 9), at(21, 14, 19)), true)

-- Seconds for powerd's one wake-up alarm; other: the time of an alarm that KOReader set itself.
eq("no other alarm: the full hour", LockState.wakeIn(at(21, 13, 10), at(21, 14, 19)), 3000)
eq("power off in 3 days: still the full hour", LockState.wakeIn(at(21, 13, 10), at(21, 14, 19), at(24, 13, 10)), 3000)
eq("KOReader's alarm comes first: leave it", LockState.wakeIn(at(21, 13, 10), at(21, 14, 19), at(21, 13, 30)), nil)
eq("KOReader's alarm is in the past: ours", LockState.wakeIn(at(21, 13, 10), at(21, 14, 19), at(21, 13, 0)), 3000)

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
