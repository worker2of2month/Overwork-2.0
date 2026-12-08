-- Phase 2.5 duet: ring (14th; the king is struck, so Flowey leads).
-- Shape: a long orange slalom that closes the box down to the green shield,
-- then a run of three SOULs to the end. On the red heart Flowey's ring of
-- seeds spreads, the heart standing in its turning opening, and the king's
-- first ring of fire answers it. Orange: the heart
-- slides through the king's fire rings, one after another from both sides of
-- the box, each opening turning as it spreads; the last ring closes in on
-- the middle and the box closes after it, down to the shield's box. Green: a
-- volley on the shield, a rehearsal for the medley's storm. Cyan: Flowey's
-- ghost ring closes on the heart alone first (stand, then dash); in the
-- climax Flowey's ghost ring closes on the heart inside the king's
-- closing ring of fire - only the dash crosses the ghost ring, and only
-- through the fire ring's opening. Before every change of colour the box
-- stays empty for a moment. Registered in Libraries/PhaseTwoDuets.lua;
-- a.soulC is in PhaseTwoSoulBeats.lua (batch C).
local pi = math.pi

-- The shield's volley by difficulty ({kind, edge}, see a.soulC.volley). The
-- yellow trident first shows up on the side the shield already faces.
local volleys = {
    {{"stem", 1}, {"red", 3}, {"yellow", 3, after = true}, {"stem", 2}},
    {{"stem", 1}, {"red", 3}, {"yellow", 3, after = true}, {"stem", 2}, {"red", 4}, {"pair", 1}},
    {{"stem", 1}, {"red", 3}, {"yellow", 3, after = true}, {"pair", 2}, {"red", 4}, {"pair", 1}}
}
-- The box stays empty this long before every change of colour.
local settle = 0.15

return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local tells = require("DuetCStems")(kit)
    local d = a.difficulty
    local side = kingFirst and 1 or -1
    local C = a.soulC
    local hw, hh = kit.half()
    local home = {x = Arena.x, y = Arena.y, w = Arena.width, h = Arena.height}

    -- Opening, red heart: Flowey's ring of seeds spreads from beside the
    -- heart; stand in its turning opening. (The mirror: the king's ring of
    -- fire instead.)
    local function seeds()
        a.cue("flower", 2.0)
        local x, y = kit.aim(30)
        local cx, cy = kit.clamp(x - side * 46, -100, 100), kit.clamp(y - 20, -40, 40)
        local opening = math.atan(y - cy, x - cx) - side * 0.22
        a.halo(cx, cy, 14, opening, side * 0.18, 80, 1.40)
        return 0.72, 0.72 + 1.40
    end
    local function fire()
        a.cue("king", 2.0)
        local hx = kit.heart()
        return kit.fireRing{x = hx > 0 and -70 or 70, y = -hh + 30, from = 34, speed = 150, gap = 0.95,
                            spin = side * 0.30, lead = 0.90}
    end
    local first, second = seeds, fire
    if kingFirst then first, second = fire, seeds end
    local _, done1 = first()
    -- The answer comes as the first ring has spread past the heart.
    a.wait(1.30)
    local _, done2 = second()
    a.wait(math.max(done1 - 1.30, done2) + settle)

    -- Orange: the slalom. Each ring spreads from a point by a wall, its
    -- opening facing the middle at first and turning as it goes; the next
    -- starts as the last passes the middle. Hard adds one, sooner.
    a.take("orange")
    local spots = {{-side * 84, -14, 0.42}, {side * 84, 16, -0.42}, {0, -hh + 20, 0.48}, {-side * 70, hh - 22, -0.48}}
    local count = d == 3 and 4 or (d == 2 and 3 or 2)
    local step = d == 3 and 0.76 or 0.86
    for i = 1, count do
        local s = spots[i]
        a.cue("king", 1.8)
        local at = math.atan(-s[2], -s[1]) - s[3] * 0.6
        local _, done = kit.fireRing{x = s[1], y = s[2], from = 34, to = 180, speed = d == 1 and 125 or 140,
                                     gap = 1.25, at = at, spin = s[3] * (d == 3 and 1.15 or 1), lead = 0.90}
        -- The closing ring turns live just after the last spreading one is gone.
        a.wait(i < count and step or done - 0.90 + 0.05)
    end
    -- The last ring closes in on the middle; once it is small the box closes
    -- after it, down to the shield's box.
    a.cue("king", 2.4)
    local hx, hy = kit.heart()
    local speed = d == 1 and 112 or 124
    local from, to = 166, 8
    local _, ringDone = kit.fireRing{x = 0, y = 0, from = from, to = to, speed = speed, gap = 1.30,
                                     at = math.atan(hy, hx) + side * 0.90, spin = -side * 0.25, lead = 0.90}
    -- The box starts closing when the rim is 30 px from the middle.
    local closeAt = 0.90 + (from - 30) / speed
    local boxLead = 0.45
    a.wait(closeAt - boxLead)
    local _, shut = kit.reshape{w = 92, h = 92, dy = 26, lead = boxLead, time = 0.45}
    a.wait(math.max(shut, ringDone - closeAt + boxLead) + settle)

    -- Green: the shield, in the box the slalom closed.
    C.volley(kingFirst, volleys[d], 0.40, nil, home)
    a.wait(settle)
    C.release()

    -- The pause, then the climax with the cyan heart: the ghost ring closes
    -- on the heart inside the king's closing ring of fire. Stand inside it,
    -- dash out through it as it arrives, through the fire ring's opening.
    a.take("cyan")
    -- First the ghost ring alone: stand, and dash out as it arrives.
    a.cue("flower", 2.0)
    local gx, gy = kit.aim(0)
    tells.sign(gx, gy + 24, 0.95)
    a.wait(C.ghostRing(gx, gy, 46, 0.95, 0.70, 26) + 0.25)
    a.wait(0.60)
    local beats = d == 1 and 1 or 2
    for beat = 1, beats do
        a.cue("duet", 2.4)
        local x, y = kit.aim(0)
        -- The opening lies on one of the dash's eight headings, towards the middle.
        local heading = math.floor(math.atan(-y, -x) / (pi / 4) + 0.5) * (pi / 4)
        if math.abs(x) < 20 and math.abs(y) < 20 then heading = beat % 2 == 1 and pi / 2 or 0 end
        local lead = kit.lead(beat == 1 and 0.98 or 0.88)
        tells.sign(x, y + 24, lead)
        local ghost = C.ghostRing(x, y, 42, lead, 0.62 / kit.speed(1), 26)
        local _, fireDone = kit.fireRing{x = x, y = y, from = 96, to = 6, speed = kit.speed(100),
                                         gap = 1.05, at = heading, lead = lead, guide = false}
        local close = math.max(ghost, fireDone)
        a.wait(beat < beats and lead + 0.85 or close)
    end
end
