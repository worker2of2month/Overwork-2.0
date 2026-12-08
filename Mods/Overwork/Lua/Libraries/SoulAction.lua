-- The SOULs' action key in a fight (the cyan dash, the yellow shot): Z, as
-- in the menus, or either Shift. Shift is also part of Cancel, but in a fight
-- only X slows the heart (the engine's slowWalkState, and M.slow here).
local M = {}
local function key(name)
    local get = Input.GetKey
    return get and (get(name) or 0) or 0
end
local function states() return Input.Confirm or 0, key("LeftShift"), key("RightShift") end
-- True while any of the keys is down.
function M.held()
    local z, l, r = states()
    return z > 0 or l > 0 or r > 0
end
-- True on the frame one of them goes down while none was down before (so
-- a key held from the line that closed a lesson does not count).
function M.pressed()
    local z, l, r = states()
    return (z == 1 or l == 1 or r == 1) and z ~= 2 and l ~= 2 and r ~= 2
end
-- True while the slow-walk key is down: X, not Shift. With neither physically
-- down this is Input.Cancel, so scripts and replays can still set it.
function M.slow()
    local x = key("X")
    if x ~= 0 then return x > 0 end
    if key("LeftShift") ~= 0 or key("RightShift") ~= 0 then return false end
    return (Input.Cancel or 0) > 0
end
return M
