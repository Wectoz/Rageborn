-- Minimal fake of the WoW client for tests run with the system lua5.1.
Stub = { now = 0 }

local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
function Stub.secret() return SECRET end
issecretvalue = function(v) return v == SECRET end
GetTime = function() return Stub.now end

-- Runs Rageborn/<file> the way the client does: with the addon name and the shared table.
function Stub.load(file, ns)
    local chunk = assert(loadfile("Rageborn/" .. file))
    chunk("Rageborn", ns)
    return ns
end

-- A widget that accepts any call and remembers the last arguments of each; Create* calls
-- return another one (kept in Stub.regions when a test sets that to a list). A test can set a field (w.GetCenter = function ...) to answer a call.
function Stub.widget()
    local w = { calls = {}, scripts = {}, shown = true }
    return setmetatable(w, { __index = function(_, method)
        return function(self, ...)
            w.calls[method] = { ... }
            if method == "GetFont" then return "Fonts\\FRIZQT__.TTF", 12, "" end
            if method == "Show" or method == "Hide" or method == "SetShown" then
                local on = method == "Show" or method == "SetShown" and (...) and true or false
                local was = w.shown
                w.shown = on
                -- as in the client, a frame hears that it appeared or went (its own change only:
                -- a test that hides a parent fires the children's scripts itself)
                local heard = was ~= on and w.scripts[on and "OnShow" or "OnHide"]
                if heard then heard(w) end
            end
            if method == "IsVisible" or method == "IsShown" then return w.shown end
            if method == "GetFrameStrata" then return "MEDIUM" end
            if method == "SetTexture" then return true end
            if method == "SetScript" then local name, fn = ...; w.scripts[name] = fn end
            if method == "SetParent" then w.parent = (...) end      -- as tests' own CreateFrame notes a parent
            if method:match("^Create") then
                local made = Stub.widget()
                made.parent = w
                if Stub.regions then Stub.regions[#Stub.regions + 1] = made end    -- a test that wants them sets the list
                return made
            end
        end
    end })
end
