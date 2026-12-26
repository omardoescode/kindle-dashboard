-- Run from the repo root: TZ=America/Chicago luajit test/suiadapter_test.lua
package.path = "dashboard.koplugin/?.lua;" .. package.path
package.preload["logger"] = function()
    local function no() end
    return { info = no, warn = no, dbg = no }
end

local fails = 0
local function eq(name, got, want)
    local ok = got == want
    print((ok and "ok   " or "FAIL ") .. name .. ": got " .. tostring(got) .. (ok and "" or ", want " .. tostring(want)))
    if not ok then fails = fails + 1 end
end

-- KOReader's queue: nextTick runs later, in order.
local ticks = {}
package.preload["ui/uimanager"] = function()
    return { nextTick = function(_, fn) table.insert(ticks, fn) end }
end
local UIManager = require("ui/uimanager")

-- A stand-in for the Simple UI module that opens and closes screens: it writes down what was called.
local calls = {}
package.loaded["infra/sui_patches"] = {
    closeReaderToHomescreen = function(plugin, gesture)
        UIManager:nextTick(function() table.insert(calls, "home " .. plugin .. tostring(gesture)) end)
    end,
    closeReaderToLibrary = function(plugin) table.insert(calls, "library " .. plugin) end,
    showHSAfterResume = function(plugin, force) table.insert(calls, "wake " .. plugin .. tostring(force)) end,
}
local Patches = package.loaded["infra/sui_patches"]
local SUI = require("suiadapter")

SUI.aroundLeaveBook(function() table.insert(calls, "turn") end, function() table.insert(calls, "close adhkar") end)
SUI.aroundLeaveBook(function() table.insert(calls, "second install") end, function() end)
Patches.closeReaderToHomescreen("p", false)
eq("Home: nothing changes until the next tick", #calls, 0)
for _, fn in ipairs(ticks) do fn() end
eq("Home: adhkar covers the book until it is closed", table.concat(calls, ", "), "turn, home pfalse, close adhkar")
calls = {}
Patches.closeReaderToLibrary("p")
eq("Library: adhkar closes first", table.concat(calls, ", "), "turn, close adhkar, library p")

local open = true
SUI.keepAfterWake(function() return open end)
calls = {}
Patches.showHSAfterResume("p", nil)
eq("adhkar open: no Home on top after a wake-up", #calls, 0)
open = false
Patches.showHSAfterResume("p", nil)
eq("adhkar closed: Home as before", calls[1], "wake pnil")

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
