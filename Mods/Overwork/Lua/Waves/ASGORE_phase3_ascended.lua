-- Phase 3.5: Asgore holds all six SOULs. Each round mixes his own fire and
-- trident with the SOULs he now commands. A SOUL's power is announced by that
-- SOUL flying out of his chest to the heart; it returns when the power ends.
-- All coordinates are local to the 276 x 144 forge.
local forge = require("BarrierForge")({
    difficulty = Encounter.campaignDifficulty or 3,
    spell = Encounter.phaseTwoSpell,
    bait = Encounter.asgoreTauntedWave
})
local round = math.min(Encounter.phaseTwoRound or 1, 5)
local wait = forge.wait

-- Clears the box between two disciplines so each one starts readable.
local function breathe(seconds)
    forge.setMode(nil)
    forge.clearVolleys()
    wait(seconds or 0.55)
end

local rounds = {
    -- The trident first, then the cyan SOUL's dash through his cold front.
    function()
        forge.pillars(3)
        breathe()
        forge.coldSteel(3)
    end,
    -- Fire from above, the orange SOUL's moving fronts, then the purple rails.
    function()
        forge.fireRain(5, {-2, 1, 3, -1, 0})
        breathe()
        forge.bellows(3)
        breathe()
        forge.tracks(4, {0, 1, -1, 0})
    end,
    -- The green shield against his throws, the yellow SOUL's blades, the trident again.
    function()
        forge.honorGuard(6, {2, 1, 3, 4, 2, 3})
        breathe()
        forge.temperedVolley(3, {1, -2, 0})
        breathe(0.4)
        forge.pillars(2)
    end,
    -- The blue SOUL's rails, then the cyan and orange SOULs back to back.
    function()
        forge.hammerfall(3)
        breathe()
        forge.coldSteel(2)
        breathe(0.4)
        forge.bellows(2)
    end,
    -- All six SOULs in one phrase, closed by his own fire and trident.
    function()
        forge.coldSteel(2)
        breathe(0.4)
        forge.bellows(2, false)
        breathe(0.4)
        forge.tracks(3, {-1, 1, 0})
        breathe(0.4)
        forge.honorGuard(4, {1, 3, 2, 4})
        breathe(0.4)
        forge.temperedVolley(2, {-1, 2})
        breathe(0.4)
        forge.hammerfall(2)
        breathe()
        forge.fireRain(4, {0, -3, 3, 0})
        forge.pillars(3, ({0.70, 0.58, 0.50})[forge.difficulty])
    end
}

local choreography = coroutine.create(function()
    wait(0.48)
    rounds[round]()
    forge.recall()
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
