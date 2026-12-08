local M = {}
local art = "asgore_phase2/strikes/"
local colors = {
    cyan = {66, 236, 255}, orange = {255, 157, 55}, purple = {211, 105, 255},
    green = {0, 192, 0}, yellow = {255, 230, 70},
    -- Walls that only a dash crosses. Attacks are never tinted cyan or orange:
    -- in the king's swings those colours mean "stand still" and "keep moving".
    -- The wave also gives them pale lilac art, a shimmer and a dashed core
    -- (Libraries/AttackLook.lua), the same as phase 3's dash fronts.
    ghost = require("AttackLook").ghostColor
}
-- Nearly opaque, so a ghost wall never reads as a preview.
local ghostAlpha = require("AttackLook").ghostAlpha
local axis = {{1, 0}, {0, 1}, {-1, 0}, {0, -1}}
-- Windup, lunge and recovery in frames at 60 Hz.
local guardScore = {{38,14,10},{35,12,6},{29,10,5},{23,9,4},
                    {17,8,4},{14,7,3},{12,6,3}}
-- The green SOUL's guard. In a sequence, n is a stem from edge n, -n a yellow
-- trident of the king's that appears at edge n, whips round the heart and
-- strikes from the opposite edge, and {n} a stem from edge n closely followed
-- by a yellow trident from the same edge. The lesson ends on one trident;
-- phase 2.5 mixes them in.
local guardSequences = {
    lesson = {{1, 2, 3, 4, 1, 4, 3}, {2, 3, 4, 1, 2, 1, 4}},
    duet = {{1, -2, 3, {4}, -1, 4, -3}, {2, -3, 4, {1}, -2, 1, -4}}
}
local spearLook = {image = "asgore_phase2/strikes/lance", yellowImage = "asgore_phase2/strikes/lance_yellow",
                   upright = true, length = 40, scale = {0.9, 0.9}}
-- A yellow trident's flight to its orbit, its arc round the heart and the last
-- lunge, in seconds by difficulty, and the gap between the stem and the
-- trident of a pair.
local yellowFlight = {{0.26, 0.28, 0.17}, {0.24, 0.26, 0.16}, {0.22, 0.24, 0.15}}
local guardPairGap = {0.42, 0.36, 0.30}
local function held(key) return (Input[key] or 0) > 0 end
-- The dash and the shot: Z or Shift (Libraries/SoulAction.lua).
local action = require("SoulAction").held
local function clamp(n, low, high) return math.max(low, math.min(high, n)) end
local function linear(o, t) o.p.MoveTo(o.x + o.vx * t, o.y + o.vy * t) end

-- The pace of the king's brands that land wherever the heart is, and the
-- opening and crossing time of the fire wall the sliding heart steers through.
local orangeProfile = {
    {brands = 4, brandLead = 0.74, brandGap = 0.48, gap = 64, flight = 1.90},
    {brands = 5, brandLead = 0.62, brandGap = 0.41, gap = 52, flight = 1.70},
    {brands = 6, brandLead = 0.52, brandGap = 0.35, gap = 44, flight = 1.50}
}
-- The orange SOUL slides (Libraries/SoulSlide.lua).
local SoulSlide = require("SoulSlide")
-- Warning before a cyan front starts to travel. Only a dash crosses it.
local cyanLead = {1.08, 0.96, 0.84}
-- Seconds a cyan front takes to cross the box, across and along it.
local cyanFlight = {across = 1.30, along = 1.10}
-- The dash covers about 55 px, slowly enough to follow with the eye.
local dashSpeed, dashTime, dashCooldown = 185, 0.30, 0.65
local fireArt = {art .. "ember0", art .. "ember1", art .. "ember2"}
local seedArt = {art .. "seed0", art .. "seed1", art .. "seed2"}

function M.new(a)
    local self = {}
    local difficulty = a.difficulty
    local guardCount = ({4, 5, 7})[difficulty]
    local budFuse = ({1.45, 1.22, 1.02})[difficulty]
    local orangeRules = orangeProfile[difficulty]
    local pieces, pods = {}, {}
    local color, oldTint, oldTurn, facing, guard, rail, railCount, railSpacing, lastSwitch, shotTimer
    local dash, slider
    -- Set by a tutorial lesson (2.0); its brands stay set for the duet's close.
    local tutorial
    local oldField, melee, spears
    local dashFx=require("SoulDashFeedback")()

    local function piece(image, x, y, delay, life, move, danger)
        local o = a.place(image, x, y, delay, life, move, danger)
        pieces[#pieces + 1] = o
        return o
    end
    local function heart(id, x, y, life, move)
        local o = piece("ut-heart", x, y, 0, life, move)
        o.p.sprite.color32 = colors[id]
        o.p.sprite.Scale(0.65, 0.65)
        o.memory = true
        return o
    end
    local function bar(x, y, w, h, id, life)
        local o = piece("px", x, y, 0, life)
        o.p.sprite.Scale(w, h)
        o.p.sprite.color32 = colors[id]
        return o
    end
    local function clearSlide()
        if not slider then return end
        slider.clear()
        slider = nil
    end
    local function clear()
        if not color then return end
        if color == "green" or color == "purple" or dash or slider then Player.SetControlOverride(false) end
        dash = nil
        dashFx.clear()
        clearSlide()
        for _, o in ipairs(pieces) do
            if o.p.isactive then o.p.Remove() end
        end
        pieces, pods = {}, {}
        if guard then
            if melee then melee.remove(); melee=nil end
            spears.remove()
            spears = nil
            guard.remove()
            a.cue("shieldEnd",0)
            -- A wave that ends on the shield (tempest) or a revival has already
            -- asked for the action-menu box: give the old box back only mid-wave.
            if Arena.width == 92 and Arena.height == 92 then
                Arena.MoveToAndResize(oldField.x,oldField.y,oldField.w,oldField.h,true,true)
                Player.MoveTo(oldField.soulX,oldField.soulY,true)
            end
            oldField=nil
        end
        Player.sprite.color = oldTint
        Player.sprite.rotation = oldTurn
        color, guard = nil, nil
        Encounter.Call("PhaseTwoSoulCue", "clear")
    end
    self.cleanup = clear

    local function startSlide()
        Player.SetControlOverride(true)
        slider = SoulSlide.new()
    end

    local function begin(id, introductory, quiet)
        clear()
        oldTint, oldTurn, color = Player.sprite.color, Player.sprite.rotation, id
        Player.sprite.color32 = colors[id]
        -- The yellow heart points the way it shoots: up.
        if id == "yellow" then Player.sprite.rotation = 180 end
        if id=="cyan" then
            dash = {left=0, cooldown=0, held=action(), active=false, defaultX=Player.x>0 and -1 or 1, defaultY=0}
        elseif id=="orange" then
            startSlide()
        elseif id=="yellow" then
            shotTimer = 0
        end
        Encounter.Call("PhaseTwoSoulCue", id)
        -- The cyan SOUL has its own cold bell; the others keep the shared blink.
        if id == "cyan" then Audio.PlaySound("soul_cyan_on", 0.55) else Audio.PlaySound("blink", 0.35) end
        -- On the first meeting Chara stops the fight here and explains the SOUL.
        -- A colour handed over mid-duet leaves that to the SOUL's own episode.
        if a.explain and not quiet then a.explain(id) end
        if dash then dash.held = action() end
        -- After Chara's explanation the slide starts along the arrows held then.
        if slider then slider.launch() end
    end

    -- Cyan fronts span the whole box. Wait for the front and dash through it;
    -- with no arrow held, the dash goes into the advancing wall.
    local function front(direction, vertical, lead)
        dash.defaultX, dash.defaultY = vertical and 0 or -direction, vertical and -direction or 0
        local half, span = vertical and 72 or 138, vertical and 138 or 72
        local start = -direction * (half - 3)
        local flight = vertical and cyanFlight.along or cyanFlight.across
        local velocity = direction * (2 * half + 13) / flight
        local x, y = vertical and 0 or start, vertical and start or 0
        local wall = piece("px", x, y, lead, flight, linear, "root")
        wall.p.sprite.Scale(vertical and 276 or 4, vertical and 4 or 144)
        wall.p.sprite.color32 = colors.ghost
        wall.liveAlpha = ghostAlpha
        wall.p.SetVar("soulRule", "cyan")
        wall.vx, wall.vy = vertical and 0 or velocity, vertical and velocity or 0
        for at = -span + 4, span, 10 do
            local thorn = piece(art .. "briar2", vertical and at or x, vertical and y or at, lead, flight, linear)
            thorn.p.sprite.rotation = vertical and (direction > 0 and 0 or 180) or (direction > 0 and 270 or 90)
            thorn.p.sprite.color32 = colors.ghost
            thorn.liveAlpha = ghostAlpha
            thorn.p.SetVar("soulRule", "cyan")
            thorn.vx, thorn.vy = wall.vx, wall.vy
        end
        -- The front spans the box: a sign at the wall it comes from.
        if a.sign then a.sign(vertical and 0 or -direction * 126, vertical and -direction * 58 or 0, lead) end
        Audio.PlaySound("Warning", 0.28)
        return lead + flight
    end
    local function cyanFronts(direction, vertical, count, lead)
        for i = 1, count do
            local seconds = front(direction, vertical, lead)
            a.wait(i == count and seconds + 0.14 or 1.36)
        end
    end
    -- A front that does not wait: the partner's strike over it decides
    -- where the dash may land. Only while the cyan SOUL lasts.
    function self.front(direction, vertical, lead)
        assert(dash, "a dash front needs the cyan SOUL")
        return front(direction, vertical, lead)
    end

    local function thornCircle(introductory)
        local lead = introductory and 1.25 or 0.90
        -- Phase 2.0's lesson keeps its ring; phase 2.5 slows its own on top of its clock.
        local flight, radius, count = introductory and 0.85 or 0.80, 46, 28
        local cx, cy = Player.x, Player.y
        -- Follow the heart during the warning. When the ring locks, its
        -- centre stays in place; a full dash crosses even the initial rim.
        local function track(o)
            cx, cy = Player.x, Player.y
            o.p.MoveTo(cx + radius * o.dx, cy + radius * o.dy)
        end
        local function contract(o, t)
            local r = math.max(0, radius * (1 - t / flight))
            o.p.MoveTo(cx + r * o.dx, cy + r * o.dy)
        end
        for i=1,count do
            local angle = 2 * math.pi * i / count
            local dx, dy = math.cos(angle), math.sin(angle)
            local seed = piece(seedArt[1], cx+radius*dx, cy+radius*dy, lead, flight, contract, "root")
            seed.dx, seed.dy, seed.previewMotion = dx, dy, track
            seed.p.sprite.SetAnimation(seedArt, 0.13)
            seed.p.sprite.color32 = colors.ghost
            seed.liveAlpha = ghostAlpha
            seed.p.SetVar("soulRule","cyan")
        end
        Audio.PlaySound("Warning",0.30)
        a.wait(lead)
        dash.defaultX, dash.defaultY = Player.x>0 and -1 or 1, 0
        Audio.PlaySound("blink",0.30)
        a.wait(flight+0.22)
    end

    -- A wall of the king's fire sweeps the whole box with one opening, on the
    -- far side from the heart. The sliding heart has to be in the opening when
    -- the wall reaches it; the gold embers mark its edges.
    local function fireGate(direction, vertical, lead)
        local half, span = vertical and 72 or 138, vertical and 138 or 72
        local start = -direction * (half - 3)
        local flight = orangeRules.flight * (vertical and 0.62 or 1)
        local velocity = direction * (2 * half + 13) / flight
        local x, y = vertical and 0 or start, vertical and start or 0
        local along = vertical and Player.x or Player.y
        local halfGap = orangeRules.gap / 2
        local center = (along > 0 and -1 or 1) * math.min(span * 0.45, span - halfGap - 6)
        for at = -span + 3, span, 9 do
            local inside = math.abs(at - center) < halfGap
            if not inside then
                local ember = piece(fireArt[1], vertical and at or x, vertical and y or at, lead, flight, linear, "fire")
                ember.p.sprite.SetAnimation(fireArt, 0.11)
                ember.p.sprite.Scale(0.78, 0.78)
                ember.p.ppcollision = true
                ember.vx, ember.vy = vertical and 0 or velocity, vertical and velocity or 0
                if math.abs(at - center) < halfGap + 9 then ember.p.sprite.color32 = {255, 213, 106} end
            end
        end
        -- The wall spans the box: a sign where it comes in, on the heart's
        -- half of it (the gold embers mark the opening on the other half).
        if a.sign then
            local onHeart = (along > 0 and 1 or -1) * span * 0.5
            a.sign(vertical and onHeart or -direction * 126, vertical and -direction * 58 or onHeart, lead)
        end
        Audio.PlaySound("Warning_2", 0.28)
        return lead + flight
    end

    -- The king's brand locks onto the heart's spot and bursts there. The
    -- slide carries the heart away; a bounce can carry it straight back.
    local function brand(lead)
        local x, y = clamp(Player.x, -124, 124), clamp(Player.y, -59, 59)
        -- Fire hurts on every frame it touches, so the tutorial's brand
        -- bursts smaller and quicker: a slide that bounces back meets less of it.
        local core = piece(fireArt[1], x, y, lead, tutorial and 0.12 or 0.26, nil, "fire")
        core.p.sprite.SetAnimation(fireArt, 0.08)
        local size = tutorial and 1.1 or 1.45
        core.p.sprite.Scale(size, size)
        core.p.ppcollision = true
        for i = 0, 3 do
            local angle = i * math.pi / 2 + math.pi / 4
            local spark = piece(fireArt[2], x, y, lead, 0.24, linear, "fire")
            spark.vx, spark.vy = 105 * math.cos(angle), 105 * math.sin(angle)
            spark.p.sprite.Scale(0.70, 0.70)
            spark.p.ppcollision = true
        end
        Audio.PlaySound("Warning", 0.22)
    end
    local function emberChase(count, gap, lead)
        a.cue("king", count * gap + lead)
        for i = 1, count do
            brand(lead)
            a.wait(i == count and lead + 0.30 or gap)
        end
    end
    -- The king keeps branding a heart that is still orange during the closing strikes.
    function self.brands(count)
        assert(slider, "brands follow the orange SOUL")
        emberChase(count, orangeRules.brandGap, orangeRules.brandLead)
    end

    -- One wave per difficulty level on the return lap: a fire wall crosses the
    -- box while the king brands the floor under the heart. Each wave turns
    -- the wall ninety degrees, so the slide has to keep changing course.
    local function bravery(direction, vertical, secondLap, introductory)
        local waves = introductory and 1 or math.min(difficulty, secondLap and 3 or 2)
        local brands = introductory and 3 or orangeRules.brands - 2
        local gap, lead = orangeRules.brandGap, orangeRules.brandLead
        if introductory then gap, lead = 0.58, 0.82 end
        for wave = 1, waves do
            -- The lesson's first strikes go live more than a second after
            -- the heart turns orange.
            local frontEnds = fireGate(direction, vertical, introductory and 1.20 or wave == 1 and 0.94 or 0.80)
            local chase = (brands - 1) * gap + lead + 0.30
            if introductory then
                a.wait(0.35)
                chase = chase + 0.35
            end
            emberChase(brands, gap, lead)
            if frontEnds > chase then a.wait(frontEnds - chase + (wave == waves and 0.14 or 0)) end
            direction, vertical = -direction, not vertical
        end
    end

    local function threadGate(dir, safe, lead)
        local speed = dir * 250
        local secondExit = safe == railCount and safe - 1 or safe + 1
        for lane = 1, railCount do
            if lane ~= safe and not (difficulty == 1 and lane == secondExit) then
                local y = -54 + (lane-1)*railSpacing
                for j = -1, 1, 2 do
                    local node = piece(art .. "briar2", -dir * 134, y + j * 5, lead, 1.13, linear, "root")
                    node.vx, node.vy = speed, 0
                    node.p.sprite.rotation = dir > 0 and 270 or 90
                    node.p.ppcollision = true
                end
            end
        end
        Audio.PlaySound("Warning", 0.28)
    end
    -- The tutorial's close on the threads: twice the king lances the thread
    -- the heart rides while the gate under it leaves another thread open,
    -- then the next gate opens on the lanced thread again, behind the lance.
    -- The first time the open thread is the neighbour towards the middle,
    -- the second time two threads away.
    local function lessonLances(dir)
        for turn = 1, 2 do
            local lit = rail
            local aside
            if turn == 1 then aside = lit <= railCount / 2 and lit + 1 or lit - 1
            else aside = lit + 2 <= railCount and lit + 2 or lit - 2 end
            -- Lance and gate come from the same side, so the hop back has
            -- the same time wherever the heart stands on the thread.
            a.cue("duet", 1.9)
            a.spears({-54 + (lit-1)*railSpacing}, true, dir, 0.90)
            threadGate(dir, aside, 0.80)
            a.wait(0.95)
            -- A taunted king's lance flies later; so does this gate.
            a.cue("flower", 1.5)
            threadGate(dir, lit, 0.80 + (a.extraSpearWarning or 0))
            a.wait(0.95)
        end
    end
    local function threads(dir, secondLap, count, active, introductory)
        begin("purple")
        Player.SetControlOverride(true)
        railCount,railSpacing=count,108/(count-1)
        rail = clamp(1+math.floor((Player.y+54)/railSpacing+0.5),1,count)
        lastSwitch = 0
        for lane = 1,count do
            local thread = bar(0, -54+(lane-1)*railSpacing, 276, 1, "purple", math.huge)
            thread.memory = true
            thread.p.sprite.color32 = {108, 48, 134}
        end
        local first = rail == count and rail-1 or rail == 1 and 2 or rail+dir
        -- In the lesson the first gate goes live more than a second after
        -- the heart turns purple; the second keeps its distance behind it.
        threadGate(dir, first, introductory and 1.20 or 0.90)
        a.wait(introductory and 1.30 or 1.12)
        local second = first<=count/2 and first+2 or first-2
        threadGate(dir, second, 0.80)
        if secondLap then
            a.wait(1.10)
            threadGate(dir, second <= count/2 and count or 1, 0.90)
        end
        if introductory and not active then
            -- Until the second gate has passed the heart's lane.
            a.wait(0.98)
            lessonLances(dir)
            -- Until the last gate has left the box.
            a.wait(0.99 + (a.extraSpearWarning or 0))
            return
        end
        if not active then a.wait(2.08); return end
        -- Once the last gate has passed, the king lances the thread the heart
        -- rides. The next gate opens on that same thread behind the lance,
        -- so step off it and come back.
        a.wait(1.20)
        local lit = rail
        a.cue("king", 2)
        a.spears({-54 + (lit-1)*railSpacing}, true, dir, 0.90)
        a.wait(0.95)
        threadGate(dir, lit, 0.90)
        a.wait(2.14)
    end

    local function guardStrike(side,beat)
        local dx, dy = axis[side][1], axis[side][2]
        if melee then melee.remove() end
        -- At least a third of a second to read the side from the growing vine.
        local lead,travel,recovery=math.max(beat[1],20)/60,beat[2]/60,beat[3]/60
        a.cue("shieldFlower",side)
        melee=require("PhaseTwoGuardStrike")(side,lead,travel,recovery)
        local strike=melee
        -- The stem moves in real seconds; a slowed attack clock still
        -- schedules the contact box on the stem's own frames.
        local tempo=a.tempo or 1
        -- The inner edge of this four-pixel contact box is the leading pixel
        -- of the attacking stem. Flowey's sprite supplies all artwork.
        local o=piece("px",dx*48,dy*48,lead*tempo,(travel+1/60)*tempo,function(b)
            b.p.MoveTo(dx*(strike.distance+2),dy*(strike.distance+2))
            if not b.crossedShield and strike.distance<=24 then
                b.crossedShield=true
                if facing==side then
                    strike.block()
                    guard.block(side)
                    b.p.Remove()
                    Audio.PlaySound("dang",0.27)
                end
            end
        end,"root")
        o.previewAlpha,o.liveAlpha=0,0
        o.p.sprite.alpha=0
        o.p.sprite.Scale(4,4)
        o.p.SetVar("shieldSide", side)
        -- Real time of contact with the shield, as on the king's tridents.
        o.p.SetVar("shieldAt", Time.time + lead + travel * 28 / 51)
        Audio.PlaySound("toss",0.26)
        return lead+travel+recovery
    end
    -- The king throws a yellow trident from side: it lands after contact
    -- seconds, or at the soonest a readable windup allows. Returns the beat's length.
    local function yellowTrident(side, beat, contact)
        local approach, whip, lunge = table.unpack(yellowFlight[difficulty])
        local lunged = spears.contact(0, lunge, true, approach, whip)
        local wind = math.max(beat[1], 24) / 60 + 0.16
        if contact then wind = math.max(0.30, contact - lunged) end
        local exit = 0.18
        a.cue("king", 1.2)
        local style = side == 1 and "thrustLeft" or side == 3 and "thrustRight" or "drive"
        a.throw(wind, style)
        spears.throw(side, wind, lunge, exit, true, approach, whip)
        Audio.PlaySound("Warning_2", 0.28)
        return spears.length(wind, lunge, exit, true, approach, whip)
    end
    local function shield(kingFirst, secondLap, introductory)
        oldField={x=Arena.x,y=Arena.y,w=Arena.width,h=Arena.height,soulX=Player.x,soulY=Player.y}
        local sideLength=92
        -- Keep the lower wall and its incoming strikes clear of the HP readout.
        local bottom=oldField.y+(oldField.h-sideLength)/2+42
        Arena.MoveToAndResize(oldField.x,bottom,sideLength,sideLength,true,true)
        Player.MoveTo(0,0,true)
        begin("green")
        Player.SetControlOverride(true)
        facing = 2
        guard = require("GreenSoulGuard")()
        spears = require("GuardSpears")(spearLook)
        local order = kingFirst and {1, 2, 3, 4} or {3, 4, 1, 2}
        local sequence = guardSequences[introductory and "lesson" or "duet"][secondLap and 2 or 1]
        if introductory then
            -- The tutorial: a breath to see the shield, three stems with
            -- readable windups, then two yellow tridents. Each appears on the
            -- side the shield faces, so the side to turn to is the opposite one.
            a.wait(0.45)
            for i = 1, 3 do
                a.wait(guardStrike(order[sequence[i]], guardScore[i]) * (a.tempo or 1) - 0.001)
            end
            for _ = 1, 2 do
                a.wait(yellowTrident(facing, guardScore[1]) * (a.tempo or 1) - 0.001)
            end
            return
        end
        local beats = {}
        for i = 1, guardCount do beats[i] = sequence[i] end
        if introductory then beats[#beats + 1] = -1 end
        for i, edge in ipairs(beats) do
            local score = guardScore[math.min(i, #guardScore)]
            local beatSeconds
            if type(edge) == "table" then
                -- The stem lands first; the trident behind it a moment later.
                local side = order[edge[1]]
                beatSeconds = guardStrike(side, score)
                local lead, travel = math.max(score[1], 20) / 60, score[2] / 60
                local stemContact = lead + travel * 28 / 51
                beatSeconds = math.max(beatSeconds, yellowTrident(side, score, stemContact + guardPairGap[difficulty]))
            elseif edge < 0 then
                beatSeconds = yellowTrident(order[-edge], score)
            else
                beatSeconds = guardStrike(order[edge], score)
            end
            -- Resume on the scored frame despite floating-point accumulation.
            a.wait(beatSeconds*(a.tempo or 1)-0.001)
        end
    end

    -- A shot bud bursts into harmless sparks.
    local function burst(x, y)
        for i = 0, 5 do
            local angle = i * math.pi / 3
            local spark = piece("px", x, y, 0, 0.22, linear)
            spark.vx, spark.vy = 95 * math.cos(angle), 95 * math.sin(angle)
            spark.p.sprite.Scale(3, 3)
            spark.p.sprite.color32 = colors.yellow
        end
        Audio.PlaySound("dang", 0.35)
    end
    local function podFan(x, y)
        local heading = math.atan(Player.y - y, Player.x - x)
        local pairs = difficulty <= 2 and 1 or 2
        local burning = Encounter.phaseTwoPattern == "bloom"
        for i = -pairs, pairs do
            local angle = heading + i * 0.32
            -- The fan flashes translucently at the pod first, showing its rays.
            local s = piece(burning and fireArt[1] or seedArt[1], x + 14 * math.cos(angle), y + 14 * math.sin(angle),
                            0.32, 1.28, linear, burning and "fire" or "root")
            if burning then
                s.p.sprite.SetAnimation(fireArt, 0.11)
                s.p.sprite.rotation = math.deg(angle) - 90
            end
            s.vx, s.vy = 223 * math.cos(angle), 223 * math.sin(angle)
            s.p.ppcollision = true
        end
        Audio.PlaySound("toss", 0.36)
    end
    local function captiveBud(dir)
        local stop = clamp(Player.x + dir * 40, -105, 105)
        local x, y = stop + dir * 25, 61
        local drag, fuse = 0.29, budFuse
        local bud = piece(art .. "pod0", x, y, 0, drag + fuse, function(o, t)
            o.p.MoveTo(stop + (x - stop) * math.max(0, 1 - t / drag), y)
            if t >= drag and not o.bound then o.bound = true end
        end)
        bud.p.sprite.SetAnimation({art .. "pod0", art .. "pod1", art .. "pod2"}, (drag + fuse) / 3)
        bud.p.sprite.loopmode = "ONESHOT"
        bud.expire = function() podFan(stop, y) end
        pods[#pods + 1] = bud
        Audio.PlaySound("Warning", 0.28)
    end
    local function shoot()
        local x, y = Player.x, Player.y + 5
        local shot = piece("px", x, y, 0, 0.68, function(o, t)
            local height = y + t * 252
            o.p.MoveTo(x, height)
            for _, pod in ipairs(pods) do
                if pod.p.isactive and math.abs(pod.p.x - x) <= 10
                   and o.previousY <= pod.p.y + 10 and height >= pod.p.y - 10 then
                    local bx, by = pod.p.x, pod.p.y
                    pod.expire = nil
                    -- A shot flower bud never opens: its waiting petals go with it.
                    for _, petal in ipairs(pod.petals or {}) do
                        if petal.p.isactive then petal.p.Remove() end
                    end
                    pod.p.Remove()
                    o.p.Remove()
                    burst(bx, by)
                    return
                end
            end
            o.previousY = height
        end)
        shot.previousY = y
        shot.p.sprite.Scale(3, 8)
        shot.p.sprite.color32 = colors.yellow
        Audio.PlaySound("toss", 0.17)
    end
    -- While the yellow SOUL lasts, the flower's own buds can be shot before
    -- they open, and the bloom never comes.
    function self.offerPod(bud, petals)
        if color ~= "yellow" then return end
        bud.petals = petals
        pods[#pods + 1] = bud
    end
    -- Captive buds land beside the heart and burst into a fan unless shot.
    -- On the return lap Hard drops a second bud on the far side: shoot one,
    -- dodge the other's fan.
    -- The tutorial's lesson drops two buds; the duet's closing strikes bring
    -- more, so it hands over as the last fan fires.
    local function shooting(dir, secondLap, introductory)
        begin("yellow")
        shotTimer = 0
        local total = ({secondLap and 3 or 2, secondLap and 4 or 3, secondLap and 5 or 3})[difficulty]
        if introductory then total = 2 end
        local gap = ({1.30, 1.10, 0.95})[difficulty]
        for i = 1, total do
            a.cue("flower", 1.75)
            captiveBud(dir)
            if secondLap and difficulty == 3 and i % 2 == 0 then captiveBud(-dir) end
            dir = -dir
            a.wait(i == total and 0.29 + budFuse + (introductory and 0.40 or 1.05) or gap)
        end
    end

    -- One fire wall; the brands chase the slide while it crosses.
    local function orangeRelay(direction, vertical)
        local frontEnds = fireGate(direction, vertical, 0.94)
        local brands = difficulty == 3 and 3 or 2
        local chase = brands * orangeRules.brandGap + orangeRules.brandLead
        emberChase(brands, orangeRules.brandGap, orangeRules.brandLead)
        if frontEnds > chase then a.wait(frontEnds - chase + 0.14) end
    end

    -- With persist, a cyan, orange or yellow SOUL stays on after its own
    -- episode: the pair's closing strikes are dodged with it, and the wave's
    -- end (or the next SOUL) restores the red heart.
    function self.play(soul, kingFirst, secondLap, introductory, pattern, persist)
        if introductory then tutorial = true end
        local dir = kingFirst and 1 or -1
        if secondLap then dir = -dir end
        if soul == "bravery" then
            begin("orange", introductory)
            bravery(dir, secondLap, secondLap, introductory)
        elseif soul == "patience" then
            begin("cyan", introductory)
            thornCircle(introductory)
            if not introductory then
                cyanFronts(dir, secondLap, ({1, 2, 2})[difficulty], cyanLead[difficulty])
            else
                -- The lesson's second step: one pale front alone, before the
                -- duet's close sends fronts with other strikes.
                cyanFronts(dir, false, 1, 1.08)
            end
        elseif soul == "relay" then
            local id = secondLap and "orange" or "cyan"
            local function run(direction, vertical)
                if id == "cyan" then cyanFronts(direction, vertical, 1, cyanLead[difficulty])
                else orangeRelay(direction, vertical) end
            end
            begin(id)
            run(dir, secondLap)
            id = id == "cyan" and "orange" or "cyan"
            -- Both hearts stay visible while the old colour crosses to its new owner.
            local x, y = -dir * 40, 42
            local tx, ty = dir * 40, 42
            heart(color, x, y, 0.54)
            heart(id, tx, ty, 0.54)
            local from, to = colors[color], colors[id]
            local spark = piece("px", x, y, 0, 0.54, function(o, t)
                local u = math.min(1, t / 0.50)
                o.p.MoveTo(x + (tx - x) * u, y + (ty - y) * u)
                o.p.sprite.color32 = {from[1] + (to[1] - from[1]) * u,
                                      from[2] + (to[2] - from[2]) * u,
                                      from[3] + (to[3] - from[3]) * u}
            end)
            spark.p.sprite.Scale(5, 5)
            spark.p.sprite.rotation = 45
            a.wait(0.54)
            begin(id)
            run(-dir, not secondLap)
        elseif soul == "perseverance" then
            -- Weave is the longest duet and closes on its tightest strands, so it
            -- keeps three gates; the other thread duets add the lance.
            threads(dir, secondLap, (pattern=="weave" or pattern=="switchback") and 5 or 4,
                    persist and pattern ~= "weave", introductory)
        elseif soul == "kindness" then shield(kingFirst, secondLap, introductory)
        elseif soul == "justice" then shooting(dir, secondLap, introductory)
        else error("unknown phase two SOUL: " .. tostring(soul)) end
        -- Rails and the shield box reshape the field, so those always end here.
        -- The tutorial's lessons keep the colour as well: each duet closes
        -- with strikes that use the SOUL it has just taught.
        if (persist or introductory) and (color == "cyan" or color == "orange" or color == "yellow") then
            -- The episode is over though the colour stays; replays and tests listen for this.
            a.hint("soulHold")
        else
            clear()
        end
    end
    -- SOUL phrases added for the reworked 2.5 duets, one block per batch so
    -- the batches can be written side by side. Each block only adds new
    -- functions to self; nothing above is changed for them.
    -- batch A (afterimage, vents, hedge, switchback)
    -- The duets only see the wave's moves, so batch A's phrases are handed to
    -- them as a.soulA.
    local soulA = {}
    a.soulA = soulA
    -- Purple threads with nothing on them: the duet brings its own walls. The
    -- heart snaps to the nearest thread. Returns the threads' heights, bottom
    -- first. They stay until the next colour or the wave's end.
    function soulA.rails(count)
        begin("purple", false, true)
        Player.SetControlOverride(true)
        railCount, railSpacing = count, 108 / (count - 1)
        rail = clamp(1 + math.floor((Player.y + 54) / railSpacing + 0.5), 1, count)
        lastSwitch = 0
        local heights = {}
        for lane = 1, count do
            heights[lane] = -54 + (lane - 1) * railSpacing
            local thread = bar(0, heights[lane], 276, 1, "purple", math.huge)
            thread.memory = true
            thread.p.sprite.color32 = {108, 48, 134}
        end
        return heights
    end
    -- The thread the purple heart rides now (1 is the bottom one).
    function soulA.rail() return rail end
    -- While the heart is yellow, its shot removes target (a wave object) and
    -- every piece in parts, and target's expire never runs.
    function soulA.offer(target, parts)
        if color ~= "yellow" then return end
        target.petals = parts
        pods[#pods + 1] = target
    end
    -- The look and rule of a wall only the cyan dash crosses.
    function soulA.ghost(o)
        o.p.sprite.color32 = colors.ghost
        o.liveAlpha = ghostAlpha
        o.p.SetVar("soulRule", "cyan")
        return o
    end
    -- The sliding heart's velocity (px/s), or 0, 0 when it is not orange.
    function soulA.slide()
        if not slider then return 0, 0 end
        return slider.vx, slider.vy
    end
    -- Ends any SOUL now: the heart is red again (for the king's coloured swings).
    function soulA.release() clear() end
    -- The shield (green) as a storm: the strikes overlap instead of waiting
    -- each other out. The small box stays quiet for settle wave seconds;
    -- then each beat {edge, at} lands on the shield `at` real seconds later
    -- (edge n: a stem of Flowey's from edge n, -n: a yellow trident of the
    -- king's that appears at edge n and strikes from the opposite one).
    -- Stems never overlap each other (one vine at a time); a trident needs
    -- reach real seconds from its throw. score: index into guardScore for the
    -- stems' windups. The box and the red heart come back at the end.
    function soulA.shieldStorm(kingFirst, beats, settle, score, reach)
        oldField={x=Arena.x,y=Arena.y,w=Arena.width,h=Arena.height,soulX=Player.x,soulY=Player.y}
        local sideLength=92
        local bottom=oldField.y+(oldField.h-sideLength)/2+42
        Arena.MoveToAndResize(oldField.x,bottom,sideLength,sideLength,true,true)
        Player.MoveTo(0,0,true)
        begin("green", false, true)
        Player.SetControlOverride(true)
        facing = 2
        guard = require("GreenSoulGuard")()
        spears = require("GuardSpears")(spearLook)
        local order = kingFirst and {1, 2, 3, 4} or {3, 4, 1, 2}
        local tempo = a.tempo or 1
        reach = reach or 1.1
        a.wait(settle or 1.0)
        local stemScore = guardScore[score or 2]
        local stemLead, stemTravel = math.max(stemScore[1], 20) / 60, stemScore[2] / 60
        local calls = {}
        for _, b in ipairs(beats) do
            local at = b[2] - (b[1] > 0 and stemLead + stemTravel * 28 / 51 or reach)
            calls[#calls + 1] = {at = math.max(0, at), edge = b[1], contact = b[2]}
        end
        table.sort(calls, function(p, q) return p.at < q.at end)
        local now, ending = 0, 0
        for _, c in ipairs(calls) do
            if c.at > now then a.wait((c.at - now) * tempo); now = c.at end
            local length
            if c.edge > 0 then length = guardStrike(order[c.edge], stemScore)
            else length = yellowTrident(order[-c.edge], stemScore, c.contact - now) end
            ending = math.max(ending, now + length)
        end
        a.wait((ending - now) * tempo - 0.001)
        clear()
    end
    -- end of batch A
    -- batch B (scythes, fuse, bloom, iris)
    -- The duets only see the wave's moves, so batch B's phrases are handed to
    -- them as a.soulB.
    local soulB = {}
    a.soulB = soulB
    -- Purple threads with nothing on them; the duet brings the hazards. The
    -- heart snaps to the nearest thread. Lanes count from the bottom thread
    -- (y = -54). The threads stay until the next colour or the wave's end.
    function soulB.rails(count)
        begin("purple", false, true)
        Player.SetControlOverride(true)
        railCount, railSpacing = count, 108 / (count - 1)
        rail = clamp(1 + math.floor((Player.y + 54) / railSpacing + 0.5), 1, count)
        lastSwitch = 0
        for lane = 1, count do
            local thread = bar(0, -54 + (lane - 1) * railSpacing, 276, 1, "purple", math.huge)
            thread.memory = true
            thread.p.sprite.color32 = {108, 48, 134}
        end
    end
    function soulB.railY(lane) return -54 + (lane - 1) * railSpacing end
    function soulB.rail() return rail end
    -- While the heart is yellow, its shot removes target (a wave object) and
    -- every piece in parts, and target's expire never runs.
    function soulB.offer(target, parts)
        if color ~= "yellow" then return end
        target.petals = parts
        pods[#pods + 1] = target
    end
    -- Gives a wave object the look and rule of a wall only the cyan dash
    -- crosses: pale ghost white, translucent when live.
    function soulB.ghost(o)
        o.p.sprite.color32 = colors.ghost
        o.liveAlpha = ghostAlpha
        o.p.SetVar("soulRule", "cyan")
        return o
    end
    -- Where a cyan dash goes with no arrow held (dx, dy: a unit direction).
    function soulB.dashDefault(dx, dy)
        if dash then dash.defaultX, dash.defaultY = dx, dy end
    end
    -- Ends any SOUL now: the heart is red again.
    function soulB.release() clear() end
    -- end of batch B
    -- batch C (volley, weave, ring, concord)
    -- The duets only see the wave's moves, so batch C's phrases are handed
    -- to them as a.soulC. Times are real seconds unless marked wave seconds.
    local soulC = {}
    a.soulC = soulC
    -- Volley's shield. beats: {kind, edge} with kind "stem" (Flowey), "red",
    -- "yellow" (the king's tridents) or "pair" (a stem, then a yellow trident
    -- from the same edge); edges are numbered as in guardSequences. Beats are
    -- spaced by their contacts with the shield, gap seconds apart (a third
    -- more for the first two), so a yellow trident may be thrown while the
    -- beat before it is still in the air; after = true throws it only once
    -- the beat before has struck. A stem waits for the stem before it. The
    -- first beat waits a breath, so nothing strikes for a second. The shield
    -- stays up until soulC.takeShield() or soulC.release(). field ({x, y, w,
    -- h} as Arena.x, Arena.y, Arena.width, Arena.height read) is the box the
    -- shield is placed in and given back to, when the duet has already
    -- closed the box towards the shield; by default the box as it is.
    function soulC.volley(kingFirst, beats, breath, gap, field)
        field = field or {x = Arena.x, y = Arena.y, w = Arena.width, h = Arena.height}
        oldField = {x = field.x, y = field.y, w = field.w, h = field.h, soulX = Player.x, soulY = Player.y}
        local sideLength = 92
        local bottom = oldField.y + (oldField.h - sideLength) / 2 + 42
        Arena.MoveToAndResize(oldField.x, bottom, sideLength, sideLength, true, true)
        Player.MoveTo(0, 0, true)
        begin("green")
        Player.SetControlOverride(true)
        facing = 2
        guard = require("GreenSoulGuard")()
        spears = require("GuardSpears")(spearLook)
        local tempo = a.tempo or 1
        local order = kingFirst and {1, 2, 3, 4} or {3, 4, 1, 2}
        local approach, whip, lunge = table.unpack(yellowFlight[difficulty])
        local exit = 0.18
        gap = gap or ({0.62, 0.50, 0.42})[difficulty]
        local function style(side) return side == 1 and "thrustLeft" or side == 3 and "thrustRight" or "drive" end
        local now, lastStart, lastContact, stemFree, finish = 0, 0, nil, 0, 0
        for i, b in ipairs(beats) do
            local score = guardScore[math.min(i, #guardScore)]
            local kind, side = b[1], order[b[2]]
            -- Offsets from the beat's start: first and last contact, length.
            local first, last, length, stemBusy, yWind, rWind, rPush
            if kind == "stem" or kind == "pair" then
                local lead, travel, recovery = math.max(score[1], 20) / 60, score[2] / 60, score[3] / 60
                first, length, stemBusy = lead + travel * 28 / 51, lead + travel + recovery, lead + travel
                last = first
            end
            if kind == "yellow" then
                yWind = math.max(score[1], 24) / 60 + 0.16
                first = spears.contact(yWind, lunge, true, approach, whip)
                last, length = first, spears.length(yWind, lunge, exit, true, approach, whip)
            elseif kind == "pair" then
                local lunged = spears.contact(0, lunge, true, approach, whip)
                yWind = math.max(0.30, first + guardPairGap[difficulty] - lunged)
                last = yWind + lunged
                length = math.max(length, spears.length(yWind, lunge, exit, true, approach, whip))
            elseif kind == "red" then
                rWind, rPush = math.max(score[1], 26) / 60 + 0.08, math.max(score[2], 9) / 60 * 1.5
                first = spears.contact(rWind, rPush)
                last, length = first, spears.length(rWind, rPush, exit)
            end
            local start = 0
            if lastContact then
                start = math.max(lastStart, lastContact + gap * (i <= 2 and 1.3 or 1) - first)
                if b.after then start = math.max(start, lastContact + 0.10) end
            end
            if stemBusy then start = math.max(start, stemFree) end
            if start > now then a.wait((start - now) * tempo - 0.001); now = start end
            if i == 1 then a.wait((breath or 0.40) * tempo) end
            if stemBusy then guardStrike(side, score) end
            if rWind then
                a.cue("king", 1.0)
                a.throw(rWind, style(side))
                spears.throw(side, rWind, rPush, exit)
                Audio.PlaySound("Warning_2", 0.28)
            elseif yWind then
                a.cue("king", 1.2)
                a.throw(yWind, style(side))
                spears.throw(side, yWind, lunge, exit, true, approach, whip)
                Audio.PlaySound("Warning_2", 0.28)
            end
            lastStart, lastContact = start, start + last
            if stemBusy then stemFree = start + stemBusy end
            finish = math.max(finish, start + length)
        end
        a.wait((finish - now) * tempo)
    end
    -- Flowey takes the shield away: the box is the home box again and the
    -- heart turns yellow, with nothing on the field.
    function soulC.takeShield()
        Audio.PlaySound("flowey_lunge", 0.50)
        Audio.PlaySound("dang", 0.40)
        a.hint("shieldTaken")
        clear()
        begin("yellow", false, true)
        a.hint("soulHold")
    end
    -- The king's brands on this difficulty: seconds between brands and each
    -- brand's warning (wave seconds, as a.brands plays them).
    function soulC.brandPace() return orangeRules.brandGap, orangeRules.brandLead end
    -- Anything the yellow heart may shoot down: a hit on target removes it
    -- and every piece in parts. Only while the heart is yellow.
    function soulC.offer(target, parts)
        if color ~= "yellow" then return end
        target.petals = parts
        pods[#pods + 1] = target
    end
    -- Purple threads with no gate of their own; the duet brings the gates.
    -- Lanes count from the bottom thread (y = -54).
    function soulC.threads(count)
        begin("purple")
        Player.SetControlOverride(true)
        railCount, railSpacing = count, 108 / (count - 1)
        rail = clamp(1 + math.floor((Player.y + 54) / railSpacing + 0.5), 1, count)
        lastSwitch = 0
        local bars = {}
        for lane = 1, count do
            local thread = bar(0, -54 + (lane - 1) * railSpacing, 276, 1, "purple", math.huge)
            thread.memory = true
            thread.p.sprite.color32 = {108, 48, 134}
            bars[lane] = thread
        end
        return bars
    end
    function soulC.railY(lane) return -54 + (lane - 1) * railSpacing end
    function soulC.rail() return rail end
    -- A gate of briars runs along every thread but those in open (a set of
    -- lanes), from the left (dir 1) or the right. Wave seconds: it reaches
    -- the far wall lead + 1.13 after the call.
    function soulC.gate(dir, open, lead)
        local speed = dir * 250
        for lane = 1, railCount do
            if not open[lane] then
                local y = -54 + (lane - 1) * railSpacing
                for j = -1, 1, 2 do
                    local node = piece(art .. "briar2", -dir * 134, y + j * 5, lead, 1.13, linear, "root")
                    node.vx, node.vy = speed, 0
                    node.p.sprite.rotation = dir > 0 and 270 or 90
                    node.p.ppcollision = true
                end
            end
        end
        Audio.PlaySound("Warning", 0.28)
        return lead + 1.13
    end
    -- Ends any SOUL now: the heart is red again.
    function soulC.release() clear() end
    -- A ring of pale ghost seeds closes on x, y from radius in flight wave
    -- seconds after lead; only the cyan dash crosses it. Returns its end.
    function soulC.ghostRing(x, y, radius, lead, flight, count)
        assert(dash, "a ghost ring needs the cyan SOUL")
        count = count or 28
        for i = 1, count do
            local angle = 2 * math.pi * i / count
            local dx, dy = math.cos(angle), math.sin(angle)
            local s = piece(seedArt[1], x + radius * dx, y + radius * dy, lead, flight, function(o, t)
                local r = math.max(0, radius * (1 - t / flight))
                o.p.MoveTo(x + r * dx, y + r * dy)
            end, "root")
            s.p.sprite.SetAnimation(seedArt, 0.13)
            s.p.sprite.color32 = colors.ghost
            s.liveAlpha = ghostAlpha
            s.p.SetVar("soulRule", "cyan")
        end
        Audio.PlaySound("Warning", 0.30)
        -- With no arrow held the dash leaves towards the middle.
        dash.defaultX, dash.defaultY = x > 0 and -1 or 1, 0
        return lead + flight
    end
    -- end of batch C
    -- batch D (the final medley)
    -- The medley (Libraries/PhaseTwoMedley.lua) runs all its parts on one
    -- clock, so its SOUL phrases are handed to it as a.soulD and none of them
    -- waits: each casts at once and returns when its hazards are gone, in wave
    -- seconds from the call unless marked real.
    local soulD = {}
    a.soulD = soulD
    -- The heart takes id at once, with no lesson. Purple first lays count
    -- threads (from y = -54 up) and snaps the heart to the nearest one.
    function soulD.become(id, count)
        begin(id, false, true)
        if id ~= "purple" then return end
        Player.SetControlOverride(true)
        railCount, railSpacing = count, 108 / (count - 1)
        rail = clamp(1 + math.floor((Player.y + 54) / railSpacing + 0.5), 1, count)
        -- An arrow still held from the colour before is not a hop.
        lastSwitch = (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
        for lane = 1, count do
            local thread = bar(0, -54 + (lane - 1) * railSpacing, 276, 1, "purple", math.huge)
            thread.memory = true
            thread.p.sprite.color32 = {108, 48, 134}
        end
    end
    -- The heart's thread and the number of threads; the y of a thread.
    function soulD.rail() return rail, railCount end
    function soulD.railY(lane) return -54 + (lane - 1) * railSpacing end
    -- Flowey's gate along every thread but safe (and a neighbour on Easy).
    function soulD.gate(dir, safe, lead)
        threadGate(dir, safe, lead)
        return lead + 1.13
    end
    -- A front of ghost thorns that only the cyan dash crosses; with no arrow
    -- held the dash goes into it. cyanLead() is this difficulty's warning.
    function soulD.front(direction, vertical, lead) return front(direction, vertical, lead) end
    function soulD.cyanLead() return cyanLead[difficulty] end
    -- Flowey's seed pod hanging at x, y, drifting drift px/s sideways. After
    -- fuse it bursts into count seeds flying out at speed for life, unless
    -- the yellow heart shoots it first; the seeds wait translucent in the pod
    -- meanwhile and travel with it.
    function soulD.pod(x, y, fuse, count, speed, life, drift)
        drift = drift or 0
        local pod = piece(art .. "pod0", x, y, 0, fuse, function(o, t) o.p.MoveTo(x + drift * t, y) end)
        pod.p.sprite.SetAnimation({art .. "pod0", art .. "pod1", art .. "pod2"}, fuse / 3)
        pod.p.sprite.loopmode = "ONESHOT"
        pod.petals = {}
        local bx = x + drift * fuse
        for i = 1, count do
            local angle = 2 * math.pi * (i - 0.5) / count
            local dx, dy = math.cos(angle), math.sin(angle)
            local s = piece(seedArt[1], bx + 9 * dx, y + 9 * dy, fuse, life, linear, "root")
            s.previewMotion = function(o)
                if pod.p.isactive then o.p.MoveTo(pod.p.x + 9 * dx, y + 9 * dy) end
            end
            s.vx, s.vy = speed * dx, speed * dy
            s.p.sprite.SetAnimation(seedArt, 0.12)
            s.p.ppcollision = true
            pod.petals[i] = s
        end
        pods[#pods + 1] = pod
        Audio.PlaySound("Warning", 0.28)
        return fuse + life
    end

    -- The shield storm. shield() raises the green box with nothing in it;
    -- guard(kind, edge, wind) throws one beat: kind "stem" (Flowey's), "red"
    -- or "yellow" (tridents of the king's magic; the medley gives his
    -- gesture), edge 1-4 as in guardSequences, wind the real seconds it shows
    -- before it moves. times(kind, wind) gives, in real seconds from the
    -- throw, its contact with the shield, its end and how long a stem keeps
    -- Flowey's arm (one stem at a time).
    local stormOrder
    local stemFrames = ({{8, 4}, {7, 3}, {6, 3}})[difficulty]
    local redPush = ({0.30, 0.24, 0.20})[difficulty]
    function soulD.shield(kingFirst)
        oldField = {x = Arena.x, y = Arena.y, w = Arena.width, h = Arena.height, soulX = Player.x, soulY = Player.y}
        local sideLength = 92
        local bottom = oldField.y + (oldField.h - sideLength) / 2 + 42
        Arena.MoveToAndResize(oldField.x, bottom, sideLength, sideLength, true, true)
        Player.MoveTo(0, 0, true)
        begin("green", false, true)
        Player.SetControlOverride(true)
        facing = 2
        guard = require("GreenSoulGuard")()
        spears = require("GuardSpears")(spearLook)
        stormOrder = kingFirst and {1, 2, 3, 4} or {3, 4, 1, 2}
    end
    function soulD.times(kind, wind)
        if kind == "stem" then
            local lead, travel, recovery = math.max(wind, 1 / 3), stemFrames[1] / 60, stemFrames[2] / 60
            return lead + travel * 28 / 51, lead + travel + recovery, lead + travel + recovery
        end
        if kind == "red" then return spears.contact(wind, redPush), spears.length(wind, redPush, 0.18), 0 end
        local approach, whip, lunge = table.unpack(yellowFlight[difficulty])
        return spears.contact(wind, lunge, true, approach, whip),
               spears.length(wind, lunge, 0.18, true, approach, whip), 0
    end
    function soulD.guard(kind, edge, wind)
        local side = stormOrder[edge]
        if kind == "stem" then
            guardStrike(side, {math.max(wind, 1 / 3) * 60, stemFrames[1], stemFrames[2]})
            return
        end
        if kind == "red" then
            spears.throw(side, wind, redPush, 0.18)
        else
            local approach, whip, lunge = table.unpack(yellowFlight[difficulty])
            spears.throw(side, wind, lunge, 0.18, true, approach, whip)
        end
        Audio.PlaySound("Warning_2", 0.28)
    end
    -- end of batch D
    function self.active() return color end
    -- In phase 2.5 a duet may hand the heart a second colour for its closing
    -- strikes, with no episode of its own. It stays until the wave ends.
    function self.take(id)
        begin(id, false, true)
        a.hint("soulHold")
    end


    local function updateDash(dt)
        local dx = (held("Right") and 1 or 0) - (held("Left") and 1 or 0)
        local dy = (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
        local length = math.sqrt(dx * dx + dy * dy)
        if length == 0 then dx, dy = dash.defaultX, dash.defaultY
        else dx, dy = dx / length, dy / length end
        local pressed = action()
        dash.cooldown = math.max(0, dash.cooldown - dt)
        if pressed and not dash.held and dash.cooldown == 0 then
            dash.dx, dash.dy = dx, dy
            dash.left, dash.cooldown = dashTime, dashCooldown
            Player.SetControlOverride(true)
            dashFx.start()
        end
        dash.held = pressed
        dash.active = dash.left > 0
        if dash.active then
            dx, dy = dash.dx, dash.dy
            local step = math.min(dt, dash.left)
            local fromX,fromY=Player.absx,Player.absy
            Player.MoveTo(clamp(Player.x + dx * dashSpeed * step, -129, 129),
                          clamp(Player.y + dy * dashSpeed * step, -63, 63), true)
            dashFx.trace(fromX,fromY)
            dash.left = dash.left - step
            if dash.left == 0 then Player.SetControlOverride(false) end
        end
    end

    function self.update(dt)
        if dash then
            dashFx.update(dt)
            updateDash(dt)
        elseif slider then
            slider.update(dt)
        elseif color == "green" then
            facing=guard.direction(facing)
            guard.update(dt,facing)
            if melee then melee.update() end
            local blocked = spears.update(facing)
            if blocked then
                -- Tests tell a blocked trident from a blocked stem by this signal.
                a.hint("spearBlocked")
                guard.block(blocked)
                Audio.PlaySound("dang", 0.30)
            end
        elseif color == "purple" then
            local change = (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
            if change ~= 0 and change ~= lastSwitch then rail = clamp(rail + change, 1, railCount) end
            lastSwitch = change
            local horizontal = (held("Right") and 1 or 0) - (held("Left") and 1 or 0)
            local dy = clamp(-54 + (rail-1)*railSpacing - Player.y, -dt*240, dt*240)
            Player.MoveTo(clamp(Player.x + horizontal * Player.speed * dt, -129, 129), Player.y + dy, true)
        elseif color == "yellow" then
            shotTimer = math.max(0, shotTimer - dt)
            if action() and shotTimer == 0 then shoot(); shotTimer = 0.20 end
        end
    end
    function self.protects(p)
        local rule = p.GetVar("soulRule")
        if rule == "cyan" and dash and dash.active then
            dashFx.passFire()
            return true
        end
        return false
    end
    return self
end

return M
