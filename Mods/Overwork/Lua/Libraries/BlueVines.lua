-- The blue SOUL's platformer (Libraries/BluePlatforms.lua) as a phase 2.5
-- attack, with BlueTrident's interface so the wave treats it the same way:
-- update() returns true when it is over, disperse() and scorch(x, y, r) take
-- the phase-two spells, clear() puts the heart and the box back.
--
--   local attack = require("BlueVines").start{tempo = moves.tempo, length = 9.5,
--                                              script = function(P) ... end,
--                                              fistCast = false}
--
-- The box becomes the 480 x 86 strip of the blue duet. script(P) lays out the
-- choreography on P (P.at, P.platform, P.deadlyFloor, P.strike, P.flip; see
-- BluePlatforms.lua); length is when the attack ends, on the attack clock
-- (wave seconds, like P.at). The library's cues become the king's gestures:
-- an armed trident raises (the drive cels 0-8), the lock flashes his eye and
-- draws it back (8-16), the drive and the climb back follow the blade (17-52,
-- 53-79), and a cast opens his hand while the new floor glows.
-- P.flag(p, seconds) hangs the toolkit's warning sign over vine p (on the
-- side away from the floor) for that long, or over a spot with
-- P.flag({x = x, y = y}, seconds): for a vine about to sink or a lift about
-- to rise, so no change in the strip comes without a tell.
-- fistCast (or P.fistCast = true, set by the script) is for a king whose
-- trident is elsewhere: each strike is cast instead, a fist through the
-- lock's warning that opens as the blade drives. Poses only; the strikes
-- keep their timing and reach.
local Platforms = require("BluePlatforms")
local M = {}
local eyeFrames = {}
for _, name in ipairs({"normal_eyeflash1", "eyeflash1", "eyeflash3", "eyeflash3",
                       "normal_eyeflash3", "normal_eyeflash4", "normal_eyeflash5", "normal_eyeflash5"}) do
    eyeFrames[#eyeFrames + 1] = "asgore_phase1/attack/" .. name
end
eyeFrames[#eyeFrames + 1] = "empty"

function M.start(o)
    o = o or {}
    local tempo = o.tempo or 1
    local length = o.length or 10
    local old = {x = Arena.x, y = Arena.y, w = Arena.width, h = Arena.height}
    local fromX = Player.x
    -- The strip of the blue duet: as wide as the screen allows and low, so a
    -- full jump from the lower vines nearly reaches the upper edge.
    Arena.MoveToAndResize(320, 80, 480, 86, true, true)
    Player.MoveTo(math.max(-150, math.min(150, fromX)), 0, true)
    local attack, effects, cleared = {}, {}, false
    local pose, armedAt, riseFrom
    local function setPose(frame)
        if frame == pose then return end
        pose = frame
        Encounter.Call("PhaseTwoCue", {"blueDrive", frame})
    end
    local P
    local function onCue(name, value)
        local s = P.state
        if name == "lock" then
            -- A star flashes on the trident's head as it locks on its column.
            local sign = s.trident.sign or 1
            local eye = CreateSprite(eyeFrames[1], "Top")
            eye.loopmode = "ONESHOTEMPTY"
            eye.SetAnimation(eyeFrames, math.max(0.04, (s.trident.lead or 0.5) / tempo / #eyeFrames))
            eye.MoveToAbs(Player.absx - Player.x + value, Player.absy - Player.y + sign * (s.H / 2 + 28))
            effects[#effects + 1] = eye
            if o.fistCast then
                Encounter.Call("PhaseTwoCue", {"fist", math.max(0.2, (s.trident.lead or 0.5) / tempo)})
            end
        elseif name == "drive" and o.fistCast then
            Encounter.Call("PhaseTwoCue", {"open", 0.65})
        elseif name == "cast" then
            -- The king lowers the trident and opens his hand for the cast.
            setPose(nil)
            local lead = s.flip and (s.flip.at - s.clock) / tempo or 1
            Encounter.Call("PhaseTwoCue", {"open", math.max(0.46, math.min(0.86, lead))})
        end
    end
    P = Platforms.new{tempo = tempo, cue = onCue}
    local s = P.state
    -- Warning signs over vines and spots.
    local flags = {}
    function P.flag(target, seconds, quiet)
        local sp = CreateSprite("warning/warning_exclamation", "ArenaClipped")
        sp.Scale(0.4, 0.4)
        sp.color = {1, 0.76, 0.26}
        flags[#flags + 1] = {target = target, sprite = sp, til = s.clock + (seconds or 1)}
        if not quiet then Audio.PlaySound("Warning", 0.30) end
    end
    local function present(p)
        if not p.id then return true end
        for _, q in ipairs(s.platforms) do
            if q == p then return true end
        end
    end
    local function drawFlags()
        local ox, oy = Player.absx - Player.x, Player.absy - Player.y
        local away = s.gravity == "up" and -1 or 1
        for i = #flags, 1, -1 do
            local f = flags[i]
            if s.clock >= f.til or not present(f.target) then
                if f.sprite.isactive then f.sprite.Remove() end
                table.remove(flags, i)
            else
                f.sprite.MoveToAbs(ox + f.target.x, oy + f.target.y + away * 14)
                f.sprite.alpha = 0.55 + 0.45 * math.abs(math.sin(s.clock * 10))
            end
        end
    end
    -- Arming the trident raises it first.
    local strike = P.strike
    function P.strike(opts)
        armedAt = s.clock
        strike(opts)
    end
    if o.script then o.script(P) end
    o.fistCast = o.fistCast or P.fistCast

    -- The king follows the trident: the drive cels, by its phase.
    local function poseKing()
        local t = s.trident
        if s.flip or o.fistCast then return end
        if t.phase == "armed" then
            setPose(math.min(8, math.floor(8 * (s.clock - (armedAt or s.clock)) / 0.30)))
        elseif t.phase == "locked" then
            local left = math.max(0, t.at - s.clock)
            setPose(8 + math.min(8, math.floor(8 * (1 - left / math.max(0.05, t.lead or 0.5)))))
        elseif t.phase == "drive" then
            local travel = (s.H / 2 + 2 - t.tip) / (s.H - 2)
            setPose(17 + math.floor(35 * math.max(0, math.min(1, travel))))
        elseif t.phase == "planted" then
            setPose(52)
        elseif t.phase == "rise" then
            local back = (t.tip - (-s.H / 2 + 4)) / (s.H + 56)
            setPose(53 + math.floor(26 * math.max(0, math.min(1, back))))
        elseif pose then
            setPose(nil)
        end
    end

    function attack.update()
        if cleared then return true end
        P.update(Time.dt)
        -- A vine dragged out through an edge of the strip is gone (a lift
        -- still rising into it from beyond the edge stays).
        for i = #s.platforms, 1, -1 do
            local p = s.platforms[i]
            if (p.y > s.H / 2 + 4 and p.vy >= 0) or (p.y < -s.H / 2 - 4 and p.vy <= 0) then
                table.remove(s.platforms, i)
            end
        end
        poseKing()
        drawFlags()
        for i = #effects, 1, -1 do
            if not effects[i].isactive then table.remove(effects, i) end
        end
        return P.now() >= length
    end
    function attack.disperse() P.disperse() end
    function attack.scorch(x, y, radius) P.scorch(x, y, radius) end
    function attack.clear()
        if cleared then return end
        cleared = true
        P.clear()
        for _, f in ipairs(flags) do
            if f.sprite.isactive then f.sprite.Remove() end
        end
        flags = {}
        for _, e in ipairs(effects) do
            if e.isactive then e.Remove() end
        end
        effects = {}
        Encounter.Call("PhaseTwoCue", {"blueDrive"})
        Misc.StopShake()
        -- On revival the engine has already requested the action-menu box.
        if Arena.width == 480 and Arena.height == 86 then
            -- Leave at the same place in the home box, kept inside its walls.
            local x = math.max(-129, math.min(129, Player.x))
            Player.MoveTo(x, Player.y * 27 / 35, true)
            Arena.MoveToAndResize(old.x, old.y, old.w, old.h, true, true)
        end
    end
    Encounter.clearTridentEffects = attack.clear
    attack.P = P
    return attack
end

return M
