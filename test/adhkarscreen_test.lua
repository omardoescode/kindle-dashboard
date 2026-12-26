-- Run from the repo root: TZ=America/Chicago luajit test/adhkarscreen_test.lua
package.path = "dashboard.koplugin/?.lua;" .. package.path

local fails = 0
local function eq(name, got, want)
    local ok = got == want
    print((ok and "ok   " or "FAIL ") .. name .. ": got " .. tostring(got) .. (ok and "" or ", want " .. tostring(want)))
    if not ok then fails = fails + 1 end
end

local AdhkarScreen = require("adhkarscreen")

-- KOReader's rotation modes: 0 upright, 1 landscape, 2 upside down, 3 landscape the other way.
eq("portrait stays", AdhkarScreen.portrait(0), nil)
eq("upside down stays", AdhkarScreen.portrait(2), nil)
eq("landscape turns upright", AdhkarScreen.portrait(1), 0)
eq("other landscape turns upright", AdhkarScreen.portrait(3), 0)

local function after(o) return AdhkarScreen.rotationAfter(o) end
eq("opened in portrait: no rotation on close", after{ current = 0 }, nil)
eq("opened in landscape: back to it", after{ current = 0, before = 3 }, 3)
eq("landscape book, then Home: Home's rotation", after{ current = 0, before = 1, leaves_book = true }, nil)
eq("landscape book, landscape Home", after{ current = 0, before = 1, leaves_book = true, home = 3 }, 3)
eq("landscape book, rotation locked", after{ current = 0, before = 1, leaves_book = true, locked = true }, 1)
eq("upside down book, then Home", after{ current = 2, leaves_book = true }, 0)

local function home(o) return AdhkarScreen.goesHome(o) end
eq("book open: Home", home{ book = true }, true)
eq("no book: the screen it came from", home{ book = false }, false)
eq("a tab was tapped", home{ book = true, tab = true }, false)
eq("KOReader exits", home{ book = true, exiting = true }, false)
eq("asleep", home{ book = true, asleep = true }, false)

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
