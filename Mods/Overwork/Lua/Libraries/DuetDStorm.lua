-- Batch D's shield phrases: the medley's storm (Libraries/PhaseTwoMedley.lua)
-- and the tempest duet's whirlwind (Libraries/DuetTempest.lua), on the
-- green SOUL's guard (a.soulD in PhaseTwoSoulBeats.lua).
--
-- plan(soul, beats, pace) spaces the beats by their contacts with the shield
-- and returns the throws, {at, kind, edge, wind} at real seconds from the
-- call in throw order, and when the last of them is gone. A stem waits for
-- the stem before it: Flowey has one arm at the shield.
--   beats: {kind, edge} with kind "s" (Flowey's stem), "r" or "y" (a red or
--          yellow trident of the king's magic) and edge 1 right, 2 up,
--          3 left, 4 down; two of them in braces are a pair.
--   pace:  first (the first contact), gap = {first, last} (between contacts,
--          shrinking beat by beat), pair (inside a pair), wind = {first,
--          last} (the stems' windups; a red trident's is 0.04 longer) and
--          yellow (a yellow trident's windup).
-- throw(kit, soul, t) throws one: the king's tridents come with his casting
-- fist. play(a, kit, soul, throws, finish) schedules a whole plan on the wave
-- clock and waits for its end, for duets written with a.wait.
local kinds = {s = "stem", r = "red", y = "yellow"}
local M = {}

function M.plan(soul, beats, pace)
    local throws, contact, stemFree, finish = {}, nil, 0, 0
    for i, beat in ipairs(beats) do
        local u = #beats > 1 and (i - 1) / (#beats - 1) or 0
        local gap = pace.gap[1] + (pace.gap[2] - pace.gap[1]) * u
        local wind = pace.wind[1] + (pace.wind[2] - pace.wind[1]) * u
        local pair = type(beat[1]) == "table" and beat or {beat}
        for k, b in ipairs(pair) do
            local kind = kinds[b[1]]
            local w = kind == "yellow" and pace.yellow or kind == "red" and wind + 0.04 or wind
            local hit, length, busy = soul.times(kind, w)
            local target = contact and contact + (k == 1 and gap or pace.pair) or pace.first
            local at = target - hit
            if busy > 0 and at < stemFree then at = stemFree end
            contact = at + hit
            if busy > 0 then stemFree = at + busy + 1 / 60 end
            finish = math.max(finish, at + length)
            throws[#throws + 1] = {at = at, kind = kind, edge = b[2], wind = w}
        end
    end
    table.sort(throws, function(x, y) return x.at < y.at end)
    return throws, finish
end

function M.throw(kit, soul, t)
    if t.kind ~= "stem" then kit.cast(t.wind * kit.tempo) end
    soul.guard(t.kind, t.edge, t.wind)
end

function M.play(a, kit, soul, throws, finish)
    for _, t in ipairs(throws) do
        kit.after(t.at * kit.tempo, function() M.throw(kit, soul, t) end)
    end
    a.wait((finish + 0.05) * kit.tempo)
end

return M
