-- Phase 2.5 duet: tempest (15th; the king is struck, so Flowey leads).
-- Shape: a storm that blows in from both walls and closes into a whirlwind,
-- on three SOULs: purple, yellow, green.
--   red     the calm before it: a short petal storm from Flowey, its safe
--           lane turning round the eye.
--   purple  crosswinds: Flowey's gates run the threads from both walls, the
--           first open on the next thread, the second on the heart's own;
--           take the first opening, then hop back before the second gate
--           arrives. Where the two gates cross there is no time to hop, and
--           the king's fire erupts there. Twice, the second the other way.
--   yellow  the squall: Flowey's pods ride the wind across the top of the
--           box and burst over it unless shot as they pass overhead; the
--           king's wall of fire sweeps the other way, its opening drifting.
--           Shoot from inside the opening.
--   green   the climax, after the box has emptied: the whirlwind. Flowey's
--           stems and the king's tridents strike round the shield in turn,
--           closing in, turn back, and end on a stem and the yellow trident
--           behind it inside one warning. It stays slower than the medley's
--           storm, two defenses later.
-- Every gate and wall shows a warning sign at its wall first. Registered in
-- Libraries/PhaseTwoDuets.lua; a.soulD is in PhaseTwoSoulBeats.lua (batch
-- D), the shield's scheduling in Libraries/DuetDStorm.lua.
--
-- Wave seconds (real = wave / 0.85), Normal: 0 petal storm, ~4.3 purple
-- (crosswinds at +0.05 and +1.95), ~9.0 yellow (pods from +0.05, the wall
-- at +0.9), ~13.5 green (first contact 1.3 s real after it, the pair at
-- the end).
local storm = require("DuetDStorm")

-- The whirlwind's beats ({kind, edge}, see DuetDStorm): the side to guard
-- goes round 1, 2, 3, 4, turns back, and the last pair guards a side and
-- then the opposite one.
local whirls = {
    {{"s", 1}, {"r", 2}, {"s", 3}, {"y", 2}, {{"s", 1}, {"y", 1}}},
    {{"s", 1}, {"r", 2}, {"s", 3}, {"y", 2}, {"r", 3}, {"s", 2}, {{"s", 1}, {"y", 1}}},
    {{"s", 1}, {"r", 2}, {"s", 3}, {"y", 2}, {"r", 1}, {"s", 2}, {"r", 3}, {{"s", 4}, {"y", 4}}}
}
-- Real seconds (see DuetDStorm.plan); every gap is wider than the medley
-- storm's at the same difficulty.
local paces = {
    {first = 1.40, gap = {1.10, 0.90}, pair = 0.48, wind = {0.62, 0.52}, yellow = 0.44},
    {first = 1.30, gap = {0.90, 0.65}, pair = 0.40, wind = {0.56, 0.42}, yellow = 0.38},
    {first = 1.25, gap = {0.82, 0.58}, pair = 0.34, wind = {0.52, 0.38}, yellow = 0.34}
}

return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local d = a.difficulty
    local side = kingFirst and 1 or -1
    local S = a.soulD
    local function pick(easy, normal, hard) return ({easy, normal, hard})[d] end
    -- A gate shows a warning sign at the wall it enters from.
    local function gate(dir, open, lead)
        kit.sign(-dir * 124, 0, lead)
        return S.gate(dir, open, lead)
    end
    -- A phrase's own clock: at(t) waits until t, lasts(s) notes that
    -- something cast now lasts s, settle() waits until all of it is gone.
    local now, last = 0, 0
    local function phrase() now, last = 0, 0 end
    local function at(t)
        if t > now then a.wait(t - now); now = t end
    end
    local function lasts(seconds) last = math.max(last, now + seconds) end
    local function settle() at(last + 0.05) end

    -- Red: the calm before it, short and thin. (The mirror opens on the
    -- king's bell.)
    if not kingFirst then
        a.cue("flower", 2.4)
        local _, done = kit.petalStorm{turn = side * pick(0.35, 0.45, 0.55), speed = kit.speed(72),
                                       count = pick(12, 14, 16), time = pick(1.2, 1.4, 1.4), lead = 0.9}
        a.wait(done + 0.05)
    else
        a.cue("king", 2.4)
        local _, done = kit.bell{corner = 1, lead = 0.9, speed = kit.speed(120)}
        a.wait(done + 0.05)
    end

    -- Purple: the crosswinds. The second gate comes `delay` after the first,
    -- from the other wall; they cross 125 * delay px past the middle, on the
    -- second gate's side, where the king's fire erupts as they meet.
    S.become("purple", 4)
    phrase()
    local delay = pick(0.70, 0.60, 0.50)
    local function crosswind(first)
        local lit, count = S.rail()
        local nextTo = lit <= count / 2 and lit + 1 or lit - 1
        a.cue("flower", 2.0)
        lasts(gate(first, nextTo, 0.95))
        lasts(gate(-first, lit, 0.95 + delay))
        local meet = 0.95 + 0.536 + delay / 2
        local lead = kit.lead(0.85)
        kit.after(meet - 0.25 - lead, function()
            a.cue("king", 1.4)
            kit.columns{xs = {first * 125 * delay}, width = 26, lead = lead, hold = 0.55}
        end)
        lasts(meet + 0.44)
    end
    at(0.05)
    crosswind(-side)
    at(0.05 + pick(2.2, 1.95, 1.8))
    crosswind(side)
    settle()

    -- Yellow: the squall. Pods enter at the wall the wind blows from and
    -- drift across the top, each bursting over the box after its fuse; the
    -- king's wall of fire comes from the other wall.
    S.become("yellow")
    phrase()
    a.cue("flower", 2.2)
    local fuse = pick(2.2, 1.9, 1.7)
    for i = 1, pick(2, 3, 4) do
        at(0.05 + (i - 1) * pick(0.60, 0.50, 0.42))
        lasts(S.pod(-side * 132, 50, fuse, pick(7, 8, 9), kit.speed(pick(95, 105, 115)), 1.3,
                    side * kit.speed(pick(60, 66, 72))))
    end
    at(0.9)
    a.cue("king", 2.4)
    lasts(select(2, kit.wall{from = side > 0 and "right" or "left", halfGap = pick(28, 24, 22),
                             drift = pick(0, 24, 36) * side, speed = kit.speed(pick(95, 105, 115)), lead = 0.9}))
    settle()

    -- Green, the climax: the box empties and closes to the shield; then the
    -- whirlwind.
    S.shield(kingFirst)
    local throws, finish = storm.plan(S, whirls[d], paces[d])
    storm.play(a, kit, S, throws, finish)
end
