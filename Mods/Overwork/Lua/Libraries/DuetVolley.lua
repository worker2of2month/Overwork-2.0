-- Phase 2.5 duet: volley (10th; the king is struck, so Flowey leads).
-- Shape: one long volley that changes hands. Flowey's vine, the king's lance
-- and Flowey's fenced lane open on the red heart; then the green shield
-- takes a volley of Flowey's stems and the king's red and yellow tridents, faster and faster,
-- until Flowey takes the shield away. The volley goes on from the ceiling:
-- the yellow heart shoots the last stems down, then dodges the king's lance
-- while it shoots. Climax: the king's fire
-- columns fence the heart in while a stem drops on it, then his ground wave
-- keeps it high while two stems fall - shoot them, there is no way round.
-- Registered in Libraries/PhaseTwoDuets.lua; helpers in DuetCStems.lua and
-- a.soulC (PhaseTwoSoulBeats.lua, batch C).
local pi = math.pi
-- The box stays empty this long before every change of colour.
local settle = 0.15

-- The shield's volley by difficulty: {kind, edge}. The first yellow trident
-- shows up on the side the shield already faces, so "opposite" reads.
local volleys = {
    {{"stem", 1}, {"red", 3}, {"yellow", 3, after = true}, {"stem", 2}, {"red", 4}, {"stem", 1}},
    {{"stem", 1}, {"red", 3}, {"yellow", 3, after = true}, {"stem", 2}, {"pair", 4}, {"red", 1}, {"stem", 3}},
    {{"stem", 1}, {"red", 3}, {"yellow", 3, after = true}, {"stem", 2}, {"red", 4}, {"pair", 1}, {"yellow", 2},
     {"pair", 4}}
}

return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local stems = require("DuetCStems")(kit)
    stems.unguided()
    local d = a.difficulty
    local side = kingFirst and 1 or -1

    -- Opening, red heart. Flowey's vine sweeps up from the floor (shelter in
    -- a top corner), then the king's lance runs down the heart's row.
    local function whip()
        a.cue("flower", 2.0)
        local from = side > 0 and 0.12 or pi - 0.12
        return kit.vineWhip{from = pi - from, to = from, lead = 0.85, time = 0.55, hold = 0.15}
    end
    local function lance()
        a.cue("king", 2.0)
        return kit.thrust{at = select(2, kit.aim(12)), dir = side > 0 and -1 or 1, lead = 0.92}
    end
    local first, second = whip, lance
    if kingFirst then first, second = lance, whip end
    local _, done1 = first()
    a.wait(0.75)
    local _, done2 = second()
    -- Then both at once: Flowey fences the heart's row, the king's lance runs it.
    local fenceAt = math.max(done1 - 0.75, done2) - 0.80
    a.wait(fenceAt)
    a.cue("flower", 2.0)
    local _, fenced = kit.fencedLane{y = select(2, kit.aim(30)), lead = 0.90, strike = 0.85}
    a.wait(math.max(fenced, 0.80) + settle)

    -- The shield. Its first beat waits a breath, so nothing strikes for a second.
    a.soulC.volley(kingFirst, volleys[d], 0.40)
    a.wait(settle)
    -- Flowey takes the shield away; the volley goes on from the ceiling.
    a.soulC.takeShield()
    a.cue("flower", 2.4)
    local hx = select(1, kit.aim(20))
    local toward = hx > 0 and -1 or 1
    local learn = {}
    local _, _, s = stems.drop{x = hx, lead = 0.95}
    learn[#learn + 1] = s
    a.wait(0.80)
    _, _, s = stems.drop{x = hx + toward * 46, lead = 0.85}
    learn[#learn + 1] = s
    a.wait(0.55)
    _, _, s = stems.drop{x = hx, lead = 0.80}
    learn[#learn + 1] = s
    -- Shot down sooner, the stems bring the next phrase sooner; an unshot
    -- stem only strikes and is gone, and the king does not wait for it.
    stems.cleared(learn, 1.20)

    -- The king joins in: his lance runs the heart's row while stems fall on
    -- it. Shoot the stem, step off the row.
    local runs = d == 1 and 1 or 2
    local joined = {}
    for run = 1, runs do
        a.cue("duet", 2.2)
        local _, _, st = stems.drop{x = select(1, kit.aim(20)), lead = 0.90}
        joined[#joined + 1] = st
        -- The last lance comes with its stem, so the phrase ends sooner.
        if run < runs then a.wait(0.30) end
        local _, thrustDone = kit.thrust{at = select(2, kit.aim(14)), dir = run % 2 == 1 and side or -side, lead = 0.95}
        -- Hard: a second stem beside the first.
        if d == 3 then
            local x = Player.x + (Player.x > 0 and -1 or 1) * 40
            _, _, st = stems.drop{x = x, lead = 0.70}
            joined[#joined + 1] = st
        end
        if run < runs then
            a.wait(1.10)
        else
            -- The pause is empty: the last lance has crossed and the stems are gone.
            a.wait(thrustDone)
            stems.cleared(joined)
        end
    end

    -- The pause, then the climax: both strike inside one warning.
    a.wait(0.60)
    a.cue("duet", 3.4)
    local hw = kit.half()
    local cx = kit.clamp(Player.x, -hw + 62, hw - 62)
    local lead, fall = kit.lead(0.93), kit.speed(115)
    kit.columns{xs = {cx - 40, cx + 40}, lead = lead, hold = d == 3 and 1.15 or 0.95}
    stems.drop{x = cx, lead = lead, speed = fall}
    if d == 3 then stems.drop{x = cx, lead = lead + 0.40, speed = fall} end
    a.wait(0.85)
    -- The king's crest keeps the heart high while the next stems fall on it.
    local _, waveDone = kit.groundWave{dir = side, height = 44, speed = kit.speed(220), lead = kit.lead(0.95)}
    local px = kit.clamp(Player.x, -hw + 50, hw - 50)
    local out = px > 0 and -1 or 1
    local last = {}
    local xs = d == 1 and {px} or (d == 2 and {px, px + out * 32} or {px, px + out * 32, px - out * 32})
    for i, x in ipairs(xs) do
        _, _, s = stems.drop{x = x, lead = kit.lead(1.03) + (i - 1) * 0.28, speed = fall}
        last[#last + 1] = s
    end
    a.wait(waveDone)
    stems.cleared(last, 0.30)
end
