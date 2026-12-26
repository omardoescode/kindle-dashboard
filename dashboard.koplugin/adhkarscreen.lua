-- Decisions of the adhkar screen: its rotation, and where its Close goes.
-- KOReader's rotation modes: 0 upright, 1 landscape, 2 upside down, 3 landscape the other way.
local AdhkarScreen = {}

-- The mode to turn to for the adhkar screen, or nil when the screen is portrait already.
function AdhkarScreen.portrait(mode)
    if mode % 2 == 1 then return 0 end
end

-- The mode to set after the adhkar screen, or nil for no change. before: the landscape mode it opened in;
-- leaves_book: Home comes next and not the book below, so the rotation of the book must not stay;
-- home: KOReader's setting for the file manager; locked: one rotation for everything.
function AdhkarScreen.rotationAfter(o)
    local mode = o.before
    if o.leaves_book and not o.locked then mode = o.home or 0 end
    if mode ~= o.current then return mode end
end

-- Close shows Home and not the book below, except when a tab goes elsewhere, KOReader exits or the Kindle sleeps.
function AdhkarScreen.goesHome(o)
    return o.book and not (o.tab or o.exiting or o.asleep) and true or false
end

-- KOReader saves the rotation of the screen as the one of the book, also while the adhkar screen has turned it.
-- Keeps mode, the rotation of the book, until the returned function runs. view: the ReaderView of the book.
function AdhkarScreen.holdBookRotation(view, mode)
    local own, orig = rawget(view, "onSaveSettings"), view.onSaveSettings
    view.onSaveSettings = function(self, ...)
        local ret = orig(self, ...)
        self.document.configurable.rotation_mode = mode
        return ret
    end
    return function() view.onSaveSettings = own end
end

return AdhkarScreen
