-- A token gives a frame count followed by the keys held during those frames.
-- For example, "20 6RU 1RZ" waits, moves up and right, then presses Confirm.
local function replayInputs(recording)
    local tokens = recording:gmatch("(%d+)([LRUDZ]*)")
    local keys = {L="Left", R="Right", U="Up", D="Down", Z="Confirm"}
    local remaining, buttons, previous = 0, "", ""
    return function()
        if remaining == 0 then
            local count, nextButtons = tokens()
            remaining, buttons = tonumber(count) or math.huge, nextButtons or ""
        end
        for letter, key in pairs(keys) do
            local held = buttons:find(letter,1,true)
            local wasHeld = previous:find(letter,1,true)
            rawset(Input, key, held and (wasHeld and 2 or 1) or (wasHeld and -1 or 0))
        end
        remaining, previous = remaining - 1, buttons
    end
end
