-- Runs fn in a child process, so slow work never freezes taps. fn returns a string; cb gets it, or nil and an error.
local UIManager = require("ui/uimanager")
local ffiutil = require("ffi/util")

return function(fn, cb)
    local pid, fd = ffiutil.runInSubProcess(function(_, child_fd)
        local ok, out, err = pcall(fn)
        if not ok then out, err = nil, out end
        ffiutil.writeToFD(child_fd, out or ("\0" .. tostring(err)), true)
    end, true)
    if not pid then return cb(nil, "no subprocess") end
    local started = os.time()
    local function check()
        if ffiutil.isSubProcessDone(pid) or ffiutil.getNonBlockingReadSize(fd) > 0 then
            local out = ffiutil.readAllFromFD(fd) or ""
            ffiutil.isSubProcessDone(pid, true)
            if out:sub(1, 1) == "\0" then return cb(nil, out:sub(2)) end
            return cb(out)
        end
        if os.time() - started > 45 then
            ffiutil.terminateSubProcess(pid)
            local function collect()
                if ffiutil.isSubProcessDone(pid) then ffiutil.readAllFromFD(fd) else UIManager:scheduleIn(1, collect) end
            end
            UIManager:scheduleIn(1, collect)
            return cb(nil, "timeout")
        end
        UIManager:scheduleIn(0.5, check)
    end
    UIManager:scheduleIn(0.5, check)
end
