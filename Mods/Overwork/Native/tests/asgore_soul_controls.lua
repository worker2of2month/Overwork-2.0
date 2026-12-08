-- Play the phase 2.5 SOUL controls inside the deck's own duets (at their deck
-- positions and fixed targets) and check each control's rules. Hits outside
-- the rules under test are ignored, so the only HP changes in this replay
-- come from those rules; dodging the duets is the route tests' job. The
-- duets are tuned often, so the counts here come from what each duet casts.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
-- Chara's first-time explanations have their own test.
require("Libraries/SoulLessons").skipAll()
local update, signal, sound = Update, PhaseTwoSoulCue, Audio.PlaySound
local phaseSignal, phaseCue = PhaseTwoSignal, PhaseTwoCue
local SoulSlide = require("Libraries/SoulSlide")

-- Each duet with its place in the deck (the wave reads it for the tier), its
-- fixed target, the SOULs it hands the heart, and what the test does:
--   rings     cyan: dash out through the toll rings closing on the heart
--   away      cyan: dash away from the pale front; dash into the pale seeds
--   into      cyan: dash into every pale front
--   interrupt cyan: dash into the fronts; an ordinary hit ends the second dash
--   steer     orange: let the slide run, then steer it up with the arrows
--   wall      orange: push the slide into the left wall
--   brands    orange: circle while the king brands the floor
--   threads   purple: hop up a thread and back
--   buds      yellow: shoot the first of Flowey's buds, leave the rest
--   stems     yellow: shoot the first stem down, leave the next
local rounds = {
    {pattern = "iris", index = 9, target = "flower", colors = {"cyan", "orange"}, rings = true, steer = true},
    {pattern = "afterimage", index = 1, target = "king", colors = {"orange", "cyan"}, wall = true, away = true},
    {pattern = "fuse", index = 6, target = "flower", colors = {"yellow", "purple"}, buds = true, threads = true},
    {pattern = "volley", index = 10, target = "king", colors = {"green", "yellow"}, stems = true},
    {pattern = "weave", index = 12, target = "flower", colors = {"cyan", "purple"}, into = true, threads = true},
    {pattern = "switchback", index = 4, target = "flower", colors = {"orange", "cyan"}, brands = true, interrupt = true},
}
local round, plan, wave, waveStart, waveEnded, active, entered, originalTint, seen = 0
local realHit
local keys = {"Up", "Down", "Left", "Right", "Confirm"}
local passed, hurt = {}, {}
-- Every heart-shaped projectile, to tell the duet's pale afterimages from a
-- helper heart beside the player's.
local hearts = {}
-- Normal movement at the start of each wave, and after a SOUL a duet takes
-- back halfway through.
local moved, releasedAt, midRelease = 0, nil, false

-- Cyan: what each frame cast (a front, a ring or a burst of pale pieces, with
-- whatever strikes came with it), the dash bursts and crossing cues, and the
-- fading trail of heart stamps.
local casts, castOf, bursts, crossed, lastDash, pending, lastPress, trail, sawFadingTrail = {}, {}, 0, {}, nil, nil, -10, {}, false
local testedRecharge, heldThrough, diagonal, outsideHit, awayHurt, intoSafe
-- Orange: the slide's trail of dark heart copies, the king's walls and brands.
local sparkTrail, paleSparks, walls, sparks, slideLast, steered, wallMinX, leftWall = {}, 0, 0, 0
-- Purple: the threads laid and how far the hops got, per layout.
local threadBars, threadYs, steps, layouts = {}, nil, 0, {}
-- Green: every projectile of the shield section, when it was made and what
-- it is, the king's yellow tridents (the first is left unguarded from
-- behind), and Flowey's stems with the sides they came from.
local guardShots, guardBorn, guardKind, yellowShots, firstYellow, spearBlocks, spearDang = {}, {}, {}, {}, nil, 0, false
local blocks, misses, takingShield, shieldTaken = 0, 0, false, 0
local shieldSprites, stems, trailSprites = {}, {}, {}
local guardSides, guardStarts = {}, {}
local guardAxes = {{1, 0}, {0, 1}, {-1, 0}, {0, -1}}
-- Yellow: what Flowey offers to the heart's shot (a bud or a stem's tip, with
-- the petals or links that go with it) and the shots themselves.
local targets, lastTarget, shots, shotFirst, lastDang = {}, nil, {}, false, -10
local budsChecked, stemsChecked = false, false

function PhaseTwoCue(action, arg)
    if action == "shieldFlower" then
        guardSides[#guardSides + 1] = arg
        guardStarts[#guardStarts + 1] = Time.frameCount
    elseif action == "shieldEnd" then
        guardStarts[#guardStarts + 1] = Time.frameCount
    end
    return phaseCue(action, arg)
end

function PhaseTwoSignal(hint)
    if hint == "spearBlocked" then
        spearBlocks = spearBlocks + 1
        spearDang = true
    elseif hint == "shieldTaken" then
        assert(active == "green", "Flowey took a shield the heart did not have")
        shieldTaken = shieldTaken + 1
    elseif hint == "soulHold" then
        -- A cyan, orange or yellow SOUL stays on through the duet's closing
        -- strikes; threads and the shield box reshape the field and never do.
        assert(active == "cyan" or active == "orange" or active == "yellow", tostring(active) .. " must end with its episode")
    end
    return phaseSignal(hint)
end

-- What a cast of pale pieces is: a front (it has a 4 px wall), a ring
-- closing from afar, or a burst opening from a bud on the heart.
local function ghostCast(cast)
    if cast.kind == nil then
        cast.kind, cast.ghosts = false, {}
        for _, p in ipairs(cast) do
            if p.isactive and p.GetVar("soulRule") == "cyan" then cast.ghosts[#cast.ghosts + 1] = p end
        end
        local cx, cy = 0, 0
        for _, p in ipairs(cast.ghosts) do
            if cast.names[p] == "px" then cast.kind, cast.wall = "front", p end
            cx, cy = cx + p.x / #cast.ghosts, cy + p.y / #cast.ghosts
        end
        if not cast.kind and #cast.ghosts >= 6 then
            local spread = 0
            for _, p in ipairs(cast.ghosts) do spread = spread + math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2) / #cast.ghosts end
            cast.kind, cast.cx, cast.cy = spread < 20 and "burst" or "ring", cx, cy
        end
    end
    return cast.kind
end
local function live(cast)
    for _, p in ipairs(cast.ghosts) do
        if p.isactive then return true end
    end
end

-- Checks on a SOUL's section of the duet, made when the heart loses it.
local function endSection()
    if active == "cyan" then
        local rings, fronts, seeds = {}, {}, {}
        for _, cast in ipairs(casts) do
            local kind = ghostCast(cast)
            local list = kind == "ring" and rings or kind == "front" and fronts or kind == "burst" and seeds
            if list then list[#list + 1] = cast end
        end
        if plan.rings then
            -- One dash per ring: a fresh press during the cooldown and a
            -- Confirm held across its end add none.
            assert(#rings >= 1 and bursts == #rings and testedRecharge and heldThrough, "held or cooling-down Confirm fired again")
            assert(crossed[1], "the protected ring crossing made no sound")
            assert(sawFadingTrail, "no fading dash trail among " .. #trail .. " heart sprites")
            assert(rings[1].safe and rings[1].escaped and not rings[1].hurt, "the dash did not cross the closing ring")
            for _, ring in ipairs(rings) do assert(ring.escaped and not ring.hurt, "a dash did not leave a closing ring") end
            assert(diagonal, "Right and Up together did not dash diagonally")
        elseif plan.away then
            assert(#fronts >= 1, "afterimage sent no pale front")
            awayHurt = fronts[1].hurt and not fronts[1].safe
            for _, burst in ipairs(seeds) do
                assert(burst.dashed and not burst.hurt, "the dash did not carry the heart through the pale seeds")
            end
        elseif plan.into then
            assert(#fronts >= 2 and bursts == #fronts, ("one dash per front: %d fronts, %d dashes"):format(#fronts, bursts))
            intoSafe = true
            for _, front in ipairs(fronts) do intoSafe = intoSafe and front.safe and not front.hurt end
        elseif plan.interrupt then
            assert(#fronts >= 2 and fronts[1].safe and not fronts[1].hurt, "a dash into the front did not cross it")
            assert(outsideHit, "the second dash was not interrupted")
        end
    elseif active == "orange" then
        assert(paleSparks > 0, "the slide left no dark copies of the heart")
        if plan.steer then
            assert(steered, "holding Up did not turn the slide upwards")
            -- Iris: the king's gate of fire crosses the sliding heart.
            assert(walls >= 1, "the orange SOUL drew no fire wall")
        end
        if plan.wall then assert(leftWall, "the heart pushed into the wall did not slide on along it") end
        if plan.brands then assert(sparks >= 4, "the king never branded the sliding heart's floor") end
    elseif active == "purple" then
        local count = threadYs and #threadYs or 0
        assert(count >= 3, "expected the purple threads, saw " .. count)
        for lane, y in ipairs(threadYs) do
            assert(math.abs(y - (-54 + (lane - 1) * 108 / (count - 1))) < 0.01, "the threads are not evenly spaced")
        end
        layouts[#layouts + 1] = {count = count, steps = steps}
    elseif active == "green" then
        assert(shieldTaken == 1, "Flowey did not take the shield away")
    elseif active == "yellow" then
        -- A held Confirm fires every 0.20 s (fuse holds it without a break).
        for i = 2, #shots do
            local gap = shots[i].time - shots[i - 1].time
            assert(gap >= 0.195 and (gap <= 0.25 or not plan.buds), ("two shots %.3f s apart"):format(gap))
        end
        if plan.buds then
            -- The shot bud's petals never fly; every other bud bursts into
            -- all of its petals.
            local petals = 0
            for i, t in ipairs(targets) do
                local flew = 0
                for _, part in ipairs(t.parts) do
                    if part.wasLive then flew = flew + 1 end
                end
                if i == 1 then assert(flew == 0, "a petal of the shot bud flew")
                else
                    assert(#t.parts > 0 and flew == #t.parts, "a bud left alone did not burst")
                    petals = petals + flew
                end
            end
            assert(#targets >= 3 and shotFirst and petals > 0 and #shots >= 3,
                   ("shoot one bud and let the others burst: %d buds, %d petals, %d shots"):format(#targets, petals, #shots))
            budsChecked = true
        elseif plan.stems then
            assert(shotFirst and #targets[1].parts > 0, "the first stem was not shot down whole")
            assert(targets[2] and not targets[2].shot and targets[2].lowest < -40,
                   "a stem left alone did not grow down past the heart")
            stemsChecked = true
        end
    end
end

function PhaseTwoSoulCue(id)
    signal(id)
    if id ~= "clear" then
        local expected = false
        for _, color in ipairs(plan.colors) do expected = expected or color == id end
        assert(expected and not seen[id], "wrong SOUL for " .. phaseTwoPattern)
        seen[id] = true
        local tint = Player.sprite.color32
        assert(tint[1] ~= originalTint[1] or tint[2] ~= originalTint[2] or tint[3] ~= originalTint[3],
               "active SOUL kept its ordinary colour")
        active, entered = id, Time.time
        if id == "cyan" then
            casts, castOf, bursts, crossed, lastDash, pending, trail, sawFadingTrail = {}, {}, 0, {}, nil, nil, {}, false
        elseif id == "orange" then
            sparkTrail, paleSparks, slideLast = {}, 0, nil
        elseif id == "purple" then
            threadBars, threadYs, steps = {}, nil, 0
        elseif id == "yellow" then
            targets, lastTarget, shots, shotFirst = {}, nil, {}, false
        end
        -- Cyan, orange and purple start from the middle of the box, so each
        -- duet's strikes come the same way. The threads are laid after this.
        if id == "cyan" or id == "orange" or id == "purple" then Player.MoveTo(0, 0, true) end
    elseif active then
        endSection()
        local tint = Player.sprite.color32
        for i = 1, 3 do assert(tint[i] == originalTint[i], "SOUL tint survived cleanup") end
        if active == "cyan" then
            for _, mark in ipairs(trail) do assert(not mark.isactive, "dash trail survived the cyan SOUL") end
        elseif active == "orange" then
            for _, mark in ipairs(sparkTrail) do assert(not mark.isactive, "the slide's trail survived the orange SOUL") end
            -- Switchback takes the orange back halfway through for the king's
            -- cyan swing: the red heart walks again at once.
            if plan.brands then releasedAt = Time.frameCount end
        elseif active == "purple" then
            for _, bar in ipairs(threadBars) do assert(not bar.isactive, "a thread survived the purple SOUL") end
        elseif active == "green" then
            assert(Arena.width == 276 and Arena.height == 144 and Arena.y == 80, "green square survived its section")
            for _, s in ipairs(shieldSprites) do assert(not s.isactive, "shield art survived cleanup") end
            for _, s in ipairs(stems) do assert(not s.isactive, "stem survived cleanup") end
            for _, s in ipairs(trailSprites) do assert(not s.isactive, "a trident's afterimage survived cleanup") end
        end
        active = nil
    end
end

Audio.PlaySound = function(name, ...)
    if active == "green" and name == "flowey_lunge" then
        -- Each stem lunges with this sound frames before it meets the shield;
        -- Flowey taking the shield away clangs on the same frame as it.
        takingShield = Time.frameCount
    elseif active == "green" and name == "dang" and takingShield == Time.frameCount then
        takingShield = false
    elseif active == "green" and name == "dang" and spearDang then
        spearDang = false
    elseif active == "green" and name == "dang" then
        local index = #guardSides
        local vine = stems[index]
        local dx, dy = table.unpack(guardAxes[guardSides[index]])
        assert(vine.spritename == "asgore_phase2/shield_vine/stop", "the stem must recoil on impact")
        local angle = math.rad(vine.rotation)
        local length = vine.width * vine.xscale
        local tipX = vine.absx + math.cos(angle) * length
        local tipY = vine.absy + math.sin(angle) * length
        assert(math.abs(tipX - Player.absx - dx * 24) < 1 and math.abs(tipY - Player.absy - dy * 24) < 1,
               "the visible stem missed the blocking edge")
        blocks = blocks + 1
    end
    -- A shot that hits bursts the target with a clang.
    if active == "yellow" and name == "dang" then lastDang = Time.frameCount end
    if active == "cyan" and name == "soul_dash" then
        bursts, lastDash = bursts + 1, Time.time
        -- The dash answers the press made for this cast; it starts from here.
        if pending then pending.dashed, pending.fromX, pending.fromY, pending = true, Player.x, Player.y, nil end
    end
    if active == "cyan" and name == "soul_dash_clear" then
        assert(bursts > 0 and not crossed[bursts], "duplicate crossing cue during one dash")
        crossed[bursts] = true
    end
    assert(not (active == "orange" and name == "soul_dash"), "the orange SOUL still dashes")
    return sound(name, ...)
end

local function watch(nextWave)
    wave, waveStart, waveEnded = nextWave, Time.frameCount, false
    -- On its last frame the wave ends before it moves anything.
    local endWave = wave.EndWave
    wave.EndWave = function(...)
        waveEnded = true
        return endWave(...)
    end
    local create = wave.CreateSprite
    wave.CreateSprite = function(name, layer, ...)
        local sprite = create(name, layer, ...)
        if active == "cyan" and name == "ut-heart" and layer == "ArenaClipped" then trail[#trail + 1] = sprite end
        if active == "orange" and name == "ut-heart" and layer == "ArenaClipped" then sparkTrail[#sparkTrail + 1] = sprite end
        if active == "green" then
            if name == "asgore_phase2/shield_vine/rest" then
                assert(#stems + 1 == #guardSides, "expected one stem per attack")
                if #stems > 0 then assert(not stems[#stems].isactive, "previous stem remained at its wall") end
                stems[#guardSides] = sprite
            elseif name == "asgore_phase2/strikes/lance_yellow" then
                -- The circling yellow trident leaves afterimages of itself.
                trailSprites[#trailSprites + 1] = sprite
            else
                assert(name:match("^Souls/Green/"), "unexpected green wave sprite: " .. name)
                shieldSprites[#shieldSprites + 1] = sprite
            end
        end
        return sprite
    end
    local hit, spawn = wave.OnHit, wave.CreateProjectile
    realHit = hit
    wave.OnHit = function(p)
        if not active or not p.GetVar("danger") or Player.isHurting then return end
        if active == "cyan" then
            -- Only the pale pieces the dash crosses are under test here.
            if p.GetVar("soulRule") ~= "cyan" then return end
            local hp = Player.hp
            hit(p)
            local cast = castOf[p]
            if cast then
                if Player.hp == hp then cast.safe, passed.cyan = true, true else cast.hurt, hurt.cyan = true, true end
            end
        elseif active == "green" then
            local hp = Player.hp
            hit(p)
            if Player.hp < hp then
                assert(p == firstYellow and p.GetVar("danger") == "trident",
                       "only the yellow trident left unguarded from behind should hit")
                misses = misses + 1
            end
        end
    end
    wave.CreateProjectile = function(name, x, y, ...)
        local p = spawn(name, x, y, ...)
        assert(name ~= "asgore_phase1/attack/forge/lane_arrow0", "a SOUL drew a direction arrow")
        if name == "ut-heart" then hearts[#hearts + 1] = {p = p, color = active} end
        if active == "cyan" then
            local cast = casts[#casts]
            if not cast or cast.frame ~= Time.frameCount then
                cast = {frame = Time.frameCount, names = {}}
                casts[#casts + 1] = cast
            end
            cast[#cast + 1], cast.names[p], castOf[p] = p, name, cast
        elseif active == "orange" then
            -- Two lips edge the opening of each wall of the king's fire.
            if name == "asgore_phase1/attack/forge/firewall_lip" then walls = walls + 0.5 end
            -- A brand bursts into four sparks round its core.
            if name == "asgore_phase2/strikes/ember1" then sparks = sparks + 1 end
        elseif active == "purple" then
            if name == "px" then threadBars[#threadBars + 1] = p end
        elseif active == "green" then
            assert(name == "px" or name == "asgore_phase2/strikes/lance" or name == "asgore_phase2/strikes/lance_yellow",
                   "the green attack drew a detached weapon or seed")
            guardShots[#guardShots + 1], guardBorn[p], guardKind[p] = p, Time.time, name
            if name == "asgore_phase2/strikes/lance_yellow" then
                firstYellow = firstYellow or p
                yellowShots[p] = true
            end
        elseif active == "yellow" then
            if name == "px" and x == Player.x and y == Player.y + 5 then
                -- The heart's shot leaves from just above it.
                shots[#shots + 1] = {p = p, time = Time.time}
            elseif name == "asgore_phase2/strikes/pod0" or name == "asgore_phase2/strikes/hook" then
                lastTarget = {p = p, frame = Time.frameCount, parts = {}, lowest = math.huge}
                targets[#targets + 1] = lastTarget
            elseif lastTarget and lastTarget.frame == Time.frameCount
                   and (name == "asgore_phase2/strikes/ember0" or name == "asgore_phase2/strikes/seed0"
                        or name == "asgore_phase2/strikes/briar2") then
                -- A bud's petals and a stem's links are made right after it.
                local parts = lastTarget.parts
                parts[#parts + 1] = p
            end
        end
        return p
    end
end

-- Presses Confirm (with arrows) for a cast. A press only dashes when Confirm
-- was up the frame before, so repeated presses skip a frame; and none comes
-- inside the last dash's recovery (0.65 s), where the arrows would only walk
-- the heart.
local function press(cast, ...)
    if Time.frameCount - lastPress < 2 or (lastDash and Time.time - lastDash < 0.66) then return end
    for _, key in ipairs({...}) do Input[key] = 2 end
    Input.Confirm = 1
    lastPress, pending = Time.frameCount, cast
end

local function driveCyan()
    local first = trail[1]
    if #trail >= 3 and first.isactive and first.alpha > 0 and first.alpha < 0.6
       and math.abs(first.absx - Player.absx) > 8 then sawFadingTrail = true end
    if plan.rings and lastDash and bursts == 1 then
        local since = Time.time - lastDash
        -- A fresh press after the burst ends is still inside its recovery.
        if since >= 0.36 and not testedRecharge then
            Input.Confirm = 1
            testedRecharge = true
            return
        end
        -- Confirm held from inside the recovery past its end does not refire.
        if since >= 0.45 and since < 1.10 then
            Input.Confirm = 2
            heldThrough = since > 0.80
            return
        end
    end
    local number = 0
    for index, cast in ipairs(casts) do
        local kind = ghostCast(cast)
        if kind then number = number + 1 end
        if kind and not cast.done and not live(cast) and not (kind == "ring" and cast.dashed) then
            -- Its pale pieces are gone; the checks at the section's end judge it.
            cast.done = true
        elseif kind == "front" and plan.interrupt and number == 2 and cast.dashed and not outsideHit
               and Time.time - lastDash > 0.04 then
            -- An ordinary attack hits the heart in the middle of the dash, and
            -- the wave ends with the dash still running.
            local seed = wave.CreateProjectile("asgore_phase2/strikes/seed0", Player.x, Player.y)
            seed.SetVar("danger", "root")
            local hp = Player.hp
            realHit(seed)
            assert(Player.hp < hp, "the dash shielded an unrelated projectile")
            outsideHit = true
            seed.Remove()
            wave.EndWave()
            return
        elseif kind == "ring" and not cast.done then
            -- The ring locks on the still heart and closes; dash out through
            -- its rim once it is well inside the dash's reach.
            local cx, cy = cast.fromX or Player.x, cast.fromY or Player.y
            local count, radius = 0, 0
            for _, p in ipairs(cast.ghosts) do
                if p.isactive and p.GetVar("danger") then
                    count = count + 1
                    radius = math.max(radius, math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2))
                end
            end
            if not cast.dashed then
                if count > 0 and radius < 34 then
                    if number == 1 then press(cast, "Right", "Up")
                    else press(cast, Player.x <= 60 and "Right" or "Left") end
                end
            elseif Time.time - lastDash > 0.31 or count == 0 then
                if number == 1 then diagonal = Player.x - cast.fromX > 31 and Player.y - cast.fromY > 31 end
                local dx, dy = Player.x - cast.fromX, Player.y - cast.fromY
                cast.escaped = dx * dx + dy * dy > (radius + 5) ^ 2
                cast.done = true
            end
            return
        elseif kind == "burst" and not cast.dashed then
            -- A bud opens on the heart into pale seeds. Step aside while it
            -- swells, then dash back through the seeds as they reach the heart.
            local nearest, opened = math.huge, false
            for _, p in ipairs(cast.ghosts) do
                if p.isactive then
                    nearest = math.min(nearest, math.sqrt((p.x - Player.x) ^ 2 + (p.y - Player.y) ^ 2))
                    opened = opened or p.GetVar("danger") ~= nil
                end
            end
            local aside = cast.cx > 0 and "Left" or "Right"
            if not cast.stepped then
                cast.stepped = Time.frameCount
            elseif Time.frameCount - cast.stepped < 15 then
                Input[aside] = 2
            elseif opened and nearest < 22 then
                press(cast, aside == "Left" and "Right" or "Left")
            end
            return
        elseif kind == "front" and not cast.dashed then
            local p = cast.wall
            if not p.isactive or not p.GetVar("danger") then return end
            local vertical = p.sprite.xscale > p.sprite.yscale
            local delta = vertical and p.y - Player.y or p.x - Player.x
            if plan.away and number == 1 then
                -- Dash away from the front: it catches the heart after the burst.
                press(cast, vertical and (delta > 0 and "Down" or "Up") or (delta > 0 and "Left" or "Right"))
            elseif math.abs(delta) < 70 then
                -- With no arrow held the dash goes into the newest front; an
                -- older one still on its way needs the arrow towards it.
                -- Pressed again until the cooldown lets it go.
                local newer = false
                for later = index + 1, #casts do newer = newer or ghostCast(casts[later]) == "front" end
                if newer then
                    press(cast, vertical and (delta > 0 and "Up" or "Down") or (delta > 0 and "Right" or "Left"))
                else
                    press(cast)
                end
            end
            return
        end
    end
end

local loop = {"Right", "Up", "Left", "Down"}
local function driveOrange()
    local frames = math.floor((Time.time - entered) * 60 + 0.5)
    if plan.steer then
        -- Let go and the slide carries on; then steer it up; then circle.
        if frames >= 45 and frames < 75 then Input.Up = 2
        elseif frames >= 75 then Input[loop[math.floor(frames / 30) % 4 + 1]] = 2 end
    elseif plan.wall then
        Input.Left = 2
    else
        Input[loop[math.floor(frames / 30) % 4 + 1]] = 2
    end
end

-- Every frame of an orange section: the heart moves, at a slide speed away
-- from the walls, and turns towards the held arrow.
local function watchSlide()
    if waveEnded then return end
    local frames = math.floor((Time.time - entered) * 60 + 0.5)
    for _, mark in ipairs(sparkTrail) do
        if mark.isactive then
            -- A darker orange than the heart, fading behind it.
            local c = mark.color32
            if c[1] == 153 and c[2] == 94 and c[3] == 33 and mark.alpha < 0.71 then paleSparks = paleSparks + 1 end
        end
    end
    local edgeX, edgeY = SoulSlide.edges()
    if slideLast then
        local dx, dy = Player.x - slideLast[1], Player.y - slideLast[2]
        local distance = math.sqrt(dx * dx + dy * dy)
        assert(distance > 0.01, "the orange SOUL stood still in " .. phaseTwoPattern)
        local function inside(x, y) return math.abs(x) < edgeX - 11 and math.abs(y) < edgeY - 11 end
        if inside(Player.x, Player.y) and inside(slideLast[1], slideLast[2]) then
            assert(distance * 60 >= 99 and distance * 60 <= 131, ("slide speed %.0f outside its range"):format(distance * 60))
        end
        -- A quarter turn takes about seven frames: by the tenth the slide
        -- that ran sideways heads up.
        if plan.steer and frames >= 55 and not steered then
            assert(dy > 0 and math.abs(dx) < dy * 0.5, "holding Up did not turn the slide upwards")
            steered = true
        end
        if plan.wall then
            wallMinX = math.min(wallMinX or 0, Player.x)
            if wallMinX <= -(edgeX - 9) and math.abs(dy) * 60 >= 40 then leftWall = true end
        end
    end
    slideLast = {Player.x, Player.y}
end

local function drivePurple()
    local age = Time.time - entered
    if not threadYs then
        threadYs = {}
        for _, bar in ipairs(threadBars) do
            if bar.isactive and bar.sprite.xscale == 276 and bar.sprite.yscale == 1 then threadYs[#threadYs + 1] = bar.y end
        end
        table.sort(threadYs)
    end
    -- The heart starts on the thread nearest the middle (the upper one of
    -- two), so the next thread up is there to hop to.
    local count = #threadYs
    if count < 3 then return end
    local spacing = 108 / (count - 1)
    local home = -54 + math.floor(54 / spacing + 0.5) * spacing
    local up = home + spacing
    -- One hop up per press even with Up held, while Right carries the heart
    -- along the thread; then one hop back down.
    if age < 0.7 then Input.Up = 2; Input.Right = 2
    elseif age > 0.85 and age < 1.6 then Input.Down = 2 end
    if age > 0.45 and age < 0.65 and math.abs(Player.y - up) < 0.01 and Player.x > 15 then steps = 1 end
    if age > 1.3 and age < 1.55 and steps == 1 and math.abs(Player.y - home) < 0.01 then steps = 2 end
end

local function driveGreen()
    -- Guard the side of the next contact, except the first yellow trident:
    -- guard the side it comes from, and it strikes from behind.
    local side, soonest, target
    for _, p in ipairs(guardShots) do
        if p.isactive then
            local at, guarded = p.GetVar("shieldAt"), p.GetVar("shieldSide")
            if at and guarded and at >= Time.time - 0.02 and (not soonest or at < soonest) then
                side, soonest, target = guarded, at, p
            end
        end
    end
    if side then
        if target == firstYellow then side = ({3, 4, 1, 2})[side] end
        Input[({"Right", "Up", "Left", "Down"})[side]] = 2
    end
    side = guardSides[#guardSides]
    if side then
        local vine = stems[#guardSides]
        local dx, dy = table.unpack(guardAxes[side])
        assert(vine.isactive and vine.absx == Player.absx + dx * 46 and vine.absy == Player.absy + dy * 46,
               "the stem must start on the inside edge of its own wall")
    end
    assert(Arena.currentwidth == 92 and Arena.currentheight == 92, "green section lost its square")
    assert(Arena.y == 148 and Player.absy == 199, "the lower attacker must clear the HP readout")
    assert(Player.x == 0 and Player.y == 0, "green directional input moved the SOUL")
end

local function driveYellow()
    -- A target is shot when it bursts with a clang and takes all its parts
    -- with it; a bud that opens leaves its petals flying.
    for i, t in ipairs(targets) do
        for _, part in ipairs(t.parts) do
            if part.isactive and part.GetVar("danger") then part.wasLive = true end
        end
        if t.p.isactive then
            t.lowest = math.min(t.lowest, t.p.y)
        elseif not t.gone then
            t.gone, t.goneAt = true, Time.time
            local whole = Time.frameCount - lastDang <= 1 and #t.parts > 0
            for _, part in ipairs(t.parts) do whole = whole and not part.isactive end
            t.shot = whole
            if i == 1 then shotFirst = whole end
        end
    end
    if not (plan.buds or plan.stems) then return end
    -- Line up under the first target and fire while it shows; leave the rest.
    local first = targets[1]
    if first and first.p.isactive then
        local distance = first.p.x - Player.x
        if math.abs(distance) > 4 then Input[distance < 0 and "Left" or "Right"] = 2 end
        if math.abs(distance) <= 8 and first.p.sprite.alpha > 0 then Input.Confirm = 2 end
    elseif first and plan.buds and Time.time - first.goneAt < 0.65 then
        -- Keep Confirm held a while to see the shots' pace; they fly up past
        -- the spot where the bud was.
        Input.Confirm = 2
    end
end

local function drive()
    if active == "cyan" then driveCyan()
    elseif active == "orange" then driveOrange(); watchSlide()
    elseif active == "purple" then drivePurple()
    elseif active == "green" then driveGreen()
    elseif active == "yellow" then driveYellow() end
end

-- No helper heart beside the player's: the only hearts a duet draws are
-- Flowey's pale afterimages, which never hurt, and none while the heart shoots.
local function checkHearts()
    for _, h in ipairs(hearts) do
        if not h.checked and h.p.isactive then
            h.checked = true
            local c = h.p.sprite.color32
            assert(c[1] == 178 and c[2] == 248 and c[3] == 201 and not h.p.GetVar("danger"), "unexpected helper heart")
            assert(h.color ~= "yellow", "a shot bud gave the heart a shield")
        end
    end
end

local function finish()
    assert(passed.cyan and hurt.cyan and steered and leftWall and outsideHit and diagonal)
    assert(awayHurt and intoSafe, "dash away from a front must not protect once it ends; dashing into it must")
    assert(not active and moved == #rounds + 1, "ending an active dash did not release its controls")
    assert(midRelease, "switchback never took the orange SOUL back halfway through")
    assert(#layouts == 2 and layouts[1].steps == 2 and layouts[2].steps == 2 and layouts[1].count ~= layouts[2].count,
           "purple failed to switch threads in both layouts")
    -- Every stem and trident is guarded but the first yellow trident, which
    -- is guarded where it appears and strikes from behind.
    local tridents, yellows = 0, 0
    for _, p in ipairs(guardShots) do
        local at = p.GetVar("shieldAt")
        if at then
            -- A stem's wind-up lasts at least 20 frames; a yellow trident
            -- shows itself, flies, turns and holds before it lunges.
            local lead = at - guardBorn[p]
            assert(lead >= 0.38, ("a contact came %.2f s after it appeared"):format(lead))
            if guardKind[p] ~= "px" then tridents = tridents + 1 end
            if yellowShots[p] then
                assert(lead >= 0.70, ("a yellow trident struck %.2f s after it appeared"):format(lead))
                yellows = yellows + 1
            end
        end
    end
    assert(#guardSides >= 2 and blocks == #guardSides and spearBlocks == tridents - 1 and misses == 1 and yellows >= 2,
           ("the shield must stop every stem and all tridents but one: %d of %d stems, %d of %d tridents, %d hits")
           :format(blocks, #guardSides, spearBlocks, tridents, misses))
    assert(#guardStarts == #guardSides + 1, "missing the start or end of a stem attack")
    assert(#shieldSprites == 4 and #stems == #guardSides, "missing shield or stem")
    assert(budsChecked and stemsChecked, "the yellow SOUL's targets were not checked")
    checkHearts()
    print("verified five SOUL controls and restored movement")
    State("DONE")
end

function Update()
    update()
    for _, key in ipairs(keys) do rawset(Input, key, 0) end
    if GetCurrentState() == "ACTIONSELECT" then
        if plan and not plan.tail then
            assert(not active, "a SOUL outlived its duet")
            for _, color in ipairs(plan.colors) do assert(seen[color], "missing a SOUL in " .. plan.pattern) end
        end
        round = round + 1
        if round > #rounds + 1 then return finish() end
        -- After the last duet one more wave starts, only to see the heart move.
        plan = rounds[round] or {pattern = rounds[1].pattern, index = rounds[1].index, target = rounds[1].target,
                                 colors = {}, tail = true}
        originalTint, seen, releasedAt = Player.sprite.color32, {}, nil
        Player.hp = Player.maxhp
        assert(phaseTwoSoulsActive, "SOUL controls must run in phase 2.5")
        phaseTwoPattern, phaseTwoTarget, phaseTwoDuetIndex = plan.pattern, plan.target, plan.index
        phaseTwoRepeat = true
        nextwaves = {"ASGORE_phase2_sixroots"}
        State("DEFENDING")
    elseif GetCurrentState() == "DEFENDING" then
        if Wave[1] ~= wave then watch(Wave[1]) end
        checkHearts()
        local age = Time.frameCount - waveStart
        if age <= 6 then
            -- Each wave starts with the red heart's own movement: nothing of
            -- the SOUL before (nor a dash a wave's end cut short) holds it.
            Input.Up = 2
            if age == 6 then
                assert(not active and Player.y > 0 and Player.y < 44 and Player.x == 0, "normal movement did not resume")
                moved = moved + 1
                Player.MoveTo(0, 0, true)
                if plan.tail then State("ACTIONSELECT") end
            end
        elseif releasedAt and not active then
            if Time.frameCount - releasedAt == 1 then Player.MoveTo(0, 0, true) end
            Input.Up = 2
            if Time.frameCount - releasedAt >= 7 then
                assert(Player.y > 0 and Player.y < 44, "normal movement did not resume")
                midRelease, releasedAt = true, nil
            end
        elseif active then
            drive()
        end
    end
end
