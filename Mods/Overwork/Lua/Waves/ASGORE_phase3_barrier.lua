-- Phase 3.0: Asgore at the barrier, beside the six capsules. Every round has
-- the same three parts so the player always knows what is coming:
--   1. his own fire or trident, with the heart still red;
--   2. one SOUL lends its power: he darkens, his eye flashes in its colour and
--      the SOUL leaves its capsule to circle him (Chara explains it the first time);
--   3. the barrier pulls the heart to the centre (the anchor spell resists it), then
--      his eye flashes cyan or orange and a stroke fills the box: stand still or keep moving.
-- The last round runs all six SOULs in one phrase. The rules of every SOUL live
-- in Libraries/BarrierForge.lua, shared with phase 3.5.
-- All coordinates are local to the 276 x 144 forge.
local forge = require("BarrierForge")({
    difficulty = Encounter.campaignDifficulty or 3,
    spell = Encounter.phaseTwoSpell,
    bait = Encounter.asgoreTauntedWave
})
local rounds = 7
local round = math.min(Encounter.phaseTwoRound or 1, rounds)
local wait = forge.wait

-- Clears the box between two parts so each one starts readable.
local function breathe(seconds)
    forge.setMode(nil)
    forge.clearVolleys()
    wait(seconds or 0.55)
end

local choreographies = {
    -- Cyan: dash through the cold front.
    function()
        forge.pillars(2)
        breathe()
        forge.coldSteel(4)
        forge.recall()
        forge.stroke(true)
    end,
    -- Orange: slide through the opening in each fire wall.
    function()
        forge.fireRain(4, {3, 5, 4, 2})
        breathe()
        forge.bellows(4)
        forge.recall()
        forge.stroke(false)
    end,
    -- Purple: change rail before the teeth sweep it.
    function()
        forge.pillars(2)
        breathe()
        forge.tracks(5, {1, -1, 0, 1, -1})
        forge.recall()
        forge.stroke(true)
    end,
    -- Green: turn the shield to each throw. A yellow trident strikes from behind.
    function()
        forge.fireRain(3, {6, 4, 5})
        breathe()
        forge.honorGuard(7, {2, 1, -4, 3, {1, -1}, -2, 3})
        forge.recall()
        forge.stroke(false)
    end,
    -- Yellow: shoot the white-hot blade.
    function()
        forge.pillars(3)
        breathe()
        forge.temperedVolley(5, {0, -1, 1, 2, -2})
        forge.recall()
        forge.stroke(true)
    end,
    -- Blue: jump the rail, then leave the column of the thrust. Between
    -- strikes the king moves the floor to another wall.
    function()
        forge.fireRain(4, {4, 6, 7, 5})
        breathe()
        forge.hammerfall(5, {"down", "up", "up", "left", "right"})
        forge.recall()
        forge.stroke(false)
    end,
    -- One phrase through all six SOULs, closed by his own fire, trident and both strokes.
    function()
        forge.coldSteel(2)
        breathe(0.45)
        forge.tracks(2, {-1, 1})
        breathe(0.45)
        forge.honorGuard(3)
        breathe(0.45)
        forge.temperedVolley(2, {1, -2})
        breathe(0.45)
        forge.bellows(2, false)
        breathe(0.45)
        forge.hammerfall(2, {"down", "up"})
        breathe()
        forge.fireRain(3, {5, 3, 4})
        forge.pillars(2)
        forge.recall()
        forge.stroke(true)
        forge.stroke(false)
    end
}

local choreography = coroutine.create(function()
    wait(0.48)
    choreographies[round]()
    breathe(0.3)
end)

Arena.MoveToAndResize(320, 80, 276, 144, true, true)
Player.MoveTo(0, 0, true)
Player.sprite.alpha = 1
Encounter.wavetimer = math.huge
local nextBeat = 0

function Update()
    if not forge.update(Time.dt) then return end
    if forge.now() >= nextBeat then
        local ok, delay = coroutine.resume(choreography)
        if not ok then error(delay) end
        if coroutine.status(choreography) == "dead" then EndWave(); return end
        nextBeat = forge.now() + delay
    end
    forge.step(Time.dt)
end

function OnHit(p)
    forge.onHit(p)
end

function EndingWave()
    Encounter.phaseTwoClearSoulWave = nil
    forge.cleanup()
end
Encounter.phaseTwoClearSoulWave = EndingWave
