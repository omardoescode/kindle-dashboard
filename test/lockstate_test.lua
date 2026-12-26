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

-- KOReader's wake-up task queue, first task first, as WakeupMgr keeps it.
local function queue(tasks)
    local q = { _task_queue = tasks or {}, unset = 0 }
    function q:addTask(secs, cb)
        table.insert(self._task_queue, { secs = secs, callback = cb })
        table.sort(self._task_queue, function(a, b) return a.secs < b.secs end)
    end
    function q:removeTasks(_, cb)
        for i = #self._task_queue, 1, -1 do
            if self._task_queue[i].callback == cb then table.remove(self._task_queue, i) end
        end
    end
    function q:unsetWakeupAlarm() self.unset = self.unset + 1 end
    return q
end
local function ours() end
local function poweroff() end
local q = queue({ { secs = 259200, callback = poweroff } })
LockState.arm(q, at(21, 13, 10), at(21, 14, 19), ours)
LockState.arm(q, at(21, 13, 50), at(21, 14, 19), ours)
eq("two sleeps: one task of ours", #q._task_queue, 2)
eq("our task is first", q._task_queue[1].callback, ours)
eq("seconds to the alarm", q._task_queue[1].secs, 600)
LockState.disarm(q, ours)
eq("unlock leaves the power off task", q._task_queue[1].callback, poweroff)
eq("unlock removes ours", #q._task_queue, 1)
eq("alarm stays for the power off task", q.unset, 0)
q = queue()
LockState.arm(q, at(21, 13, 10), at(21, 14, 19), ours)
LockState.disarm(q, ours)
eq("unlock with no other task: alarm off", q.unset, 1)

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
