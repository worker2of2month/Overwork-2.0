-- Phase 2.5 duet: pyre (13th; the king is struck, so Flowey leads).
-- Shape: the king's fire set piece, made of the first phase's echoes - the
-- furrows, the bell, the walls with gaps, the columns - with Flowey feeding
-- it: he lays the kindling and runs his gates through the king's fire. On
-- the red heart, one fire at a time, Flowey lays a vine across the box and
-- the king sets it alight, then a second, then one column of the king's
-- rises where the heart stands. Orange: the
-- king's wall comes with one wide opening, his bell tolls from a corner,
-- then his furrows burn round the sliding heart while his brands chase it.
-- Purple: the threads; a row of columns sweeps across them while Flowey's
-- gate runs down them, then the king's furrows cross them and Flowey's next
-- gate runs between the fires.
-- Climax: Flowey leaves one thread open and the king's bell rings out from
-- the middle with its exit on that thread - both inside one warning.
-- Registered in Libraries/PhaseTwoDuets.lua; helpers in DuetCStems.lua and
-- a.soulC (PhaseTwoSoulBeats.lua, batch C).
local pi = math.pi
-- The box stays empty this long before every change of colour.
local settle = 0.15

return function(a, kingFirst, reprise)
    local kit = require("DuetKit")(a)
    local tells = require("DuetCStems")(kit)
    local d = a.difficulty
    local side = kingFirst and 1 or -1
    local C = a.soulC
    local hw, hh = kit.half()
    local function gate(dir, opens, lead)
        tells.entry(dir > 0 and "left" or "right", lead)
        return C.gate(dir, opens, lead)
    end

    -- Opening, red heart, one fire at a time: Flowey lays a vine across the
    -- box beside the heart and the king's ember sets it alight; then a
    -- second vine on the heart's other side; then a single column of the
    -- king's rises under the heart.
    local function vine()
        a.cue("flower", 2.0)
        local hy = select(2, kit.heart())
        local y = kit.clamp(hy + (hy > 0 and -34 or 34), -48, 48)
        return kit.kindledVines{vertical = false, lanes = {y}, grow = 0.85, lead = 0.55, travel = 0.60, hold = 0.50}
    end
    local function column()
        a.cue("king", 2.0)
        return kit.columns{xs = {(kit.aim(20))}, lead = 0.90, hold = 0.55}
    end
    local steps = kingFirst and {column, vine, vine} or {vine, vine, column}
    local gaps = {1.45, 1.30}
    local finish = 0
    for i, step in ipairs(steps) do
        local _, done = step()
        finish = math.max(finish, done)
        if gaps[i] then
            a.wait(gaps[i])
            finish = finish - gaps[i]
        end
    end
    a.wait(finish + settle)

    -- Orange: the king's wall crosses with one wide opening; then his bell
    -- tolls from a corner - follow its exit out as the rim passes.
    a.take("orange")
    a.cue("king", 2.0)
    local from = side > 0 and "left" or "right"
    tells.entry(from, 0.90)
    local _, wallDone = kit.wall{from = from, halfGap = 32, drift = side * 24, speed = 125, lead = 0.90}
    a.wait(1.40)
    a.cue("king", 2.0)
    local corner = side > 0 and 1 or 2
    local _, bellDone = kit.bell{corner = corner, turn = side * 0.40, speed = 118, gapHalf = 0.55, lead = 0.92}
    a.wait(math.max(wallDone - 1.40, bellDone) - 0.60)
    -- The king's furrows burn round the sliding heart and his brands chase it.
    a.cue("duet", 2.4)
    local _, furrowDone = kit.furrows{vertical = true, count = 2, spacing = 96, lead = 1.00, travel = 0.50, hold = 0.50}
    a.wait(0.40)
    local brands = d == 3 and 3 or 2
    local gap, brandLead = C.brandPace()
    a.brands(brands)
    -- a.brands returns 0.30 after its last brand turns live.
    local spent = 0.40 + (brands - 1) * gap + brandLead + 0.30
    a.wait(math.max(0, furrowDone - spent) + settle)

    -- Purple: the threads. A row of the king's columns sweeps across them
    -- (step behind it) while Flowey's gate runs down them.
    C.threads(5)
    local function middleward(r, by)
        if r <= 3 then return math.min(5, r + by) end
        return math.max(1, r - by)
    end
    a.cue("king", 2.4)
    local xs = {}
    local n = d == 3 and 6 or 5
    for i = 1, n do xs[i] = -side * (hw - 24) + side * (2 * hw - 48) * (i - 1) / (n - 1) end
    local _, sweep = kit.columns{xs = xs, lead = 0.95, hold = 0.45, stagger = d == 3 and 0.26 or 0.30}
    a.wait(0.80)
    a.cue("flower", 1.8)
    local r = C.rail()
    local open = middleward(r, 1)
    local opens = {[open] = true}
    if d == 1 then opens[r] = true end
    local purple = math.max(sweep - 0.80, gate(-side, opens, 1.00))
    a.wait(purple - 0.40)
    -- The king's furrows cross the threads; Flowey's next gate leaves the
    -- heart's old thread open between them.
    a.cue("duet", 2.4)
    local _, crossed = kit.furrows{vertical = true, count = 3, spacing = 62, lead = 1.00, travel = 0.45, hold = 0.70}
    a.wait(0.70)
    local back = gate(side, {[r] = true, [d == 1 and open or r] = true}, 1.00)
    local finish = math.max(crossed - 0.70, back)
    if d == 3 then
        a.wait(0.75)
        finish = math.max(finish - 0.75, gate(-side, {[open] = true}, 0.90))
    end
    a.wait(finish)

    -- The pause, then the climax: Flowey leaves one thread open and the
    -- king's bell rings out from the middle, its exit on that thread.
    a.wait(0.60)
    a.cue("duet", 3.4)
    local lead = kit.lead(0.98)
    local target = C.rail() <= 3 and 4 or 2
    local ex = side * 100
    -- The toll: a ring of fire rings out from the middle with one exit.
    local function toll(exit, tollLead)
        tells.sign(0, 18, tollLead)
        kit.after(tollLead, function()
            Audio.PlaySound("hammerhit", 0.6)
            Misc.ShakeScreen(4, 2, false)
        end)
        local _, done = kit.fireRing{x = 0, y = 0, from = 34, speed = kit.speed(112), gap = 0.95, at = exit,
                                     lead = tollLead, guide = false}
        return done
    end
    local climax = math.max(toll(math.atan(C.railY(target), ex), lead), gate(side, {[target] = true}, lead + 0.25))
    if d >= 2 then
        -- A second toll from the middle, its exit on the far inner thread.
        a.wait(1.55)
        a.cue("duet", 2.2)
        local next = 6 - target
        local lead2 = kit.lead(0.92)
        climax = math.max(climax - 1.55, toll(math.atan(C.railY(next), -ex), lead2),
                          gate(-side, {[next] = true}, lead2 + 0.25))
    end
    a.wait(climax)
    C.release()
end
