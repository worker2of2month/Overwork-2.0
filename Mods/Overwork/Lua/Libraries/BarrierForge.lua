-- Shared rules of the barrier forge: the 276 x 144 box, the king's projectiles,
-- the six SOUL disciplines and how a hit is resolved. Waves drive it from a
-- coroutine, so every attack below may call forge.wait.
--
-- SOUL disciplines (the same rules Chara explains in SoulLessons):
--   cyan    Z with an arrow dashes through anything marked dashFront
--   orange  the heart slides and cannot stop (Libraries/SoulSlide.lua)
--   purple  the heart rides three rails; Up and Down change rail
--   green   the heart is held in a small box and turns a shield with the arrows;
--           a yellow trident whips round and strikes from behind
--   yellow  holding Z shoots; only the white-hot blade breaks
--   blue    gravity; the key away from the floor jumps; nothing parries the
--           trident, so leave its column. When the king casts, the floor moves
--           to another wall.
local forgeArt = "asgore_phase1/attack/forge/"
local art = "asgore_phase3/attacks/"
local emberArt = {"asgore_phase2/strikes/ember0", "asgore_phase2/strikes/ember1", "asgore_phase2/strikes/ember2"}
local firewalls = {art .. "firewall_0", art .. "firewall_1", art .. "firewall_2"}
local colors = {cyan = {87, 229, 253}, orange = {255, 150, 46}, purple = {203, 110, 255},
    green = {0, 192, 0}, yellow = {255, 226, 73}, blue = {37, 89, 255}}
local steel, white = {170, 188, 220}, {255, 247, 193}
-- Fronts that only a dash crosses. Attacks are never tinted cyan or orange:
-- in the king's strokes those colours mean "stand still" and "keep moving".
-- The wave dresses them as phase 2 does (Libraries/AttackLook.lua): pale lilac,
-- nearly opaque, dashed and shimmering; its previews and live pops match too.
local AttackLook = require("AttackLook")
local ghost = AttackLook.ghostColor
local SoulSlide = require("SoulSlide")

local function held(key) return (Input[key] or 0) > 0 end
-- The dash and the shot: Z or Shift (Libraries/SoulAction.lua).
local soulAction = require("SoulAction")
local function clamp(n, a, b) return math.max(a, math.min(b, n)) end

-- Gravity for the blue SOUL: the key that jumps off each floor, the unit
-- vector pointing away from it and the heart's turn (as in Libraries/bluesoul.lua).
local floors = {
    down = {jump = "Up", ax = 0, ay = 1, turn = 0}, up = {jump = "Down", ax = 0, ay = -1, turn = 180},
    left = {jump = "Right", ax = 1, ay = 0, turn = 270}, right = {jump = "Left", ax = -1, ay = 0, turn = 90}
}
-- Seconds of the king's cast before the floor moves, by difficulty.
local castLead = {0.72, 0.62, 0.54}

return function(options)
    local forge = {colors = colors, steel = steel, white = white, art = art, forgeArt = forgeArt, emberArt = emberArt}
    local difficulty = options.difficulty or 3
    local sparse = not require("Telegraphs").detailed -- the same guides on every difficulty
    local dashFx = require("SoulDashFeedback")()
    local lessons = require("SoulLessons")
    local objects, blades = {}, {}
    local look = AttackLook.new()
    local time = 0
    local mode, guard, rail, facing, jumpSpeed, gravity, slamming
    local volley, beforeVolley, slider, lesson
    local dashEnd, dashReady, dashX, dashY, dashDefault, fireReady = 0, 0, 0, 0, -1, 0
    local oldColor = Player.sprite.color
    -- Root magic: breach widens the gaps (bellows, fireRain, pillars), chain
    -- absorbs the first two hits and clears the hazards near the heart, rime
    -- runs the attack clock at pace 0.85 (the heart and the green shield's
    -- spears keep real time). Sap and mend live in Libraries/AsgoreMagic.lua.
    local ward = options.spell
    local chainCharges, chainRadius, shieldUntil = ward == "chain" and 2 or 0, 60, -1
    local pace = ward == "rime" and 0.85 or 1
    local bait = options.bait
    local wait = coroutine.yield
    local swing, strokeSide = require("ColoredSwing"), 1
    forge.wait, forge.difficulty, forge.breach = wait, difficulty, ward == "breach"
    function forge.now() return time end
    function forge.mode() return mode end

    function forge.tell(id, value)
        Encounter.Call("BarrierTell", {id, value or 0})
    end
    -- seconds are forge seconds; the king's gesture is told in real ones.
    function forge.cast(action, seconds, side)
        Encounter.Call("PhaseTwoSpear", {action, (seconds or 0) / pace, side == -1 and "cutLeft" or "cutRight"})
    end
    function forge.place(image, x, y, delay, duration, motion, danger)
        local p = CreateProjectile(image, x, y, "ArenaClipped")
        local o = {p = p, x = x, y = y, start = time + delay, duration = duration, motion = motion, danger = danger}
        p.sprite.alpha = 0.36
        objects[#objects + 1] = o
        return o
    end
    function forge.shape(image, x, y, w, h, delay, duration, kind, tint, motion)
        local o = forge.place(image, x, y, delay, duration, motion, kind)
        if kind and image ~= "px" then o.p.ppcollision = true end
        o.p.sprite.Scale(w / o.p.sprite.width, h / o.p.sprite.height)
        o.p.sprite.color32 = tint
        return o
    end
    -- Paint the projectile rectangle with battle art while keeping its collision mask.
    function forge.paint(o, image, tilesX, tilesY, vertical, longProng)
        -- A painted piece gets no outline or pop: its shader draws the art.
        o.painted = true
        local shader = o.p.sprite.shader
        shader.Set("Asgore", "barrier_attack")
        shader.SetTexture("attackInk", art .. image)
        shader.SetVector("layoutInk", {tilesX or 1, tilesY or 1, vertical and 1 or 0, longProng and 1 or 0})
    end
    function forge.linear(o, t) o.p.MoveTo(o.x + o.vx * t, o.y + o.vy * t) end
    function forge.guide(x, y, w, h, life, tint)
        return forge.shape("px", x, y, w, h, 0, life, nil, tint)
    end
    -- kind "fire" makes the king raise a burning fist instead of the trident.
    function forge.windup(seconds, side, kind)
        local lead = seconds + (bait and 0.4 or 0)
        bait = false
        forge.cast("windup", lead, side)
        if kind == "fire" then forge.tell("ring") end
        Audio.PlaySound("Warning_2", 0.30)
        return lead
    end
    function forge.clearVolleys()
        for _, o in ipairs(objects) do
            if o.danger and o.p.isactive then o.p.Remove() end
        end
    end

    function forge.setMode(id)
        if mode == "cyan" then
            dashFx.clear()
            dashEnd = 0
        elseif mode == "orange" then
            slider.clear()
            slider = nil
        elseif mode == "green" then
            guard.remove()
            volley.remove()
            -- Revival can already have requested the action-menu arena.
            if Arena.width == 92 and Arena.height == 92 then
                Arena.MoveToAndResize(beforeVolley.x, beforeVolley.y, beforeVolley.w, beforeVolley.h, true, true)
                Player.MoveTo(beforeVolley.soulX, beforeVolley.soulY, true)
            end
            guard, volley, beforeVolley = nil, nil, nil
        end
        mode = id
        Player.SetControlOverride(id == "purple" or id == "green" or id == "blue" or id == "orange")
        Player.sprite.color = oldColor
        if id then Player.sprite.color32 = colors[id] end
        -- The yellow heart points the way it shoots: up.
        Player.sprite.rotation = id == "yellow" and 180 or 0
        forge.tell(id or "clear")
        if id == "green" then
            beforeVolley = {x = Arena.x, y = Arena.y, w = Arena.width, h = Arena.height, soulX = Player.x, soulY = Player.y}
            Arena.MoveToAndResize(320, 136, 92, 92, true, true)
            Player.MoveTo(0, 0, true)
            facing = 2
            volley = require("GuardSpears")({image = forgeArt .. "kiln_trident", yellowImage = forgeArt .. "kiln_trident_yellow",
                                             length = 208, scale = {0.16, 0.40}, mark = forgeArt .. "lane_arrow0"})
            guard = require("GreenSoulGuard")()
        elseif id == "purple" then
            rail = clamp(math.floor(Player.y / 42 + 0.5), -1, 1)
        elseif id == "blue" then
            jumpSpeed, gravity = 0, "down"
        elseif id == "cyan" then
            Audio.PlaySound("soul_cyan_on", 0.55)
        elseif id == "orange" then
            slider = SoulSlide.new()
        end
        -- Chara stops the fight the first time this SOUL appears.
        local lessonId = id == "yellow" and "yellow_barrier" or id
        if id and lessons.pending(lessonId) then
            lesson = lessons.show(lessonId, id == "purple" or id == "green" or id == "blue")
            Encounter.phaseTwoLesson = true
            wait(0)
            -- After the explanation the slide starts along the arrows held then.
            if slider then slider.launch() end
        end
    end

    -- Recall: the SOUL returns, the projectiles fade and the barrier pulls the heart home.
    function forge.recall()
        forge.setMode(nil)
        forge.clearVolleys()
        forge.tell("recall")
        forge.guide(0, 0, 24, 2, 0.54, white)
        forge.guide(0, 0, 2, 24, 0.54, white)
        Audio.PlaySound("blink", 0.38)
        wait(0.54)
        Player.SetControlOverride(true)
        forge.place("empty", Player.x, Player.y, 0, 0.32, function(o, t)
            local remaining = 1 - math.min(1, t / 0.30)
            Player.MoveTo(o.x * remaining * remaining, o.y * remaining * remaining, true)
        end)
        wait(0.33)
        Player.MoveTo(0, 0, true)
        Player.SetControlOverride(false)
    end

    ---------------------------------------------------------------------------
    -- SOUL attacks. Each takes a strike count and runs inside the wave coroutine.

    -- Cyan: teeth through the floor under the heart, then a pale front to dash through.
    function forge.coldSteel(count)
        forge.setMode("cyan")
        for i = 1, count do
            local x = clamp(Player.x, -111, 111)
            local side = i % 2 == 1 and 1 or -1
            local lead = forge.windup(0.65, side)
            forge.tell("brand", side)
            for j = -1, 1 do
                local at = x + j * 13
                if not sparse then forge.guide(at, 0, 2, 144, lead, white) end
                local p = forge.shape(forgeArt .. "prong_glow0", at, 0, 148, 5, lead, 0.28, "trident", steel)
                forge.paint(p, "prong", 148 / 32, 1, false, true)
                p.p.sprite.rotation = 90
            end
            local dir = x > 0 and 1 or -1
            dashDefault = -dir
            local front = forge.shape("px", -dir * 136, 0, 6, 144, lead + 0.12, 0.96, "trident", ghost, forge.linear)
            front.vx, front.vy = dir * 284, 0
            front.liveAlpha = AttackLook.ghostAlpha
            front.p.SetVar("dashFront", true)
            wait(lead)
            forge.cast("release", 0, side)
            Audio.PlaySound("hammerhit", 0.35)
            forge.tell("halt")
            wait(1.20)
        end
    end

    -- An ordinary brand under the heart: leave the mark.
    function forge.brand(lead)
        local x, y = clamp(Player.x, -124, 124), clamp(Player.y, -59, 59)
        local core = forge.place(emberArt[1], x, y, lead, 0.26, nil, "fire")
        core.p.sprite.SetAnimation(emberArt, 0.08)
        core.p.sprite.Scale(1.45, 1.45)
        core.p.ppcollision = true
        for i = 0, 3 do
            local angle = i * math.pi / 2 + math.pi / 4
            local spark = forge.place(emberArt[2], x, y, lead, 0.24, forge.linear, "fire")
            spark.vx, spark.vy = 105 * math.cos(angle), 105 * math.sin(angle)
            spark.p.sprite.Scale(0.7, 0.7)
            spark.p.ppcollision = true
        end
        Audio.PlaySound("Warning", 0.22)
    end

    -- Orange: the heart slides and cannot stop. Each fire wall leaves one
    -- opening on the far side from the heart, its edges marked in gold, and
    -- the slide has to be in it when the wall arrives. Brands punish a
    -- careless path.
    function forge.bellows(count, brands)
        forge.setMode("orange")
        local rules = ({{count = 2, lead = 0.66, gap = 0.48}, {count = 2, lead = 0.58, gap = 0.42},
                        {count = 3, lead = 0.50, gap = 0.36}})[difficulty]
        local half = (({64, 52, 44})[difficulty] + (forge.breach and 16 or 0)) / 2
        local strips = {forgeArt .. "firewall_strip0", forgeArt .. "firewall_strip1", forgeArt .. "firewall_strip2"}
        for i = 1, count do
            local dir = i % 2 == 1 and 1 or -1
            local lead = forge.windup(0.55, dir)
            local center = (Player.y > 0 and -1 or 1) * math.min(32, 72 - half - 6)
            for _, part in ipairs({{-72, center - half}, {center + half, 72}}) do
                local h = part[2] - part[1]
                local wall = forge.shape(strips[1], -dir * 137, (part[1] + part[2]) / 2, 9, h, lead, 1.52, "fire", white, forge.linear)
                wall.p.sprite.SetAnimation(strips, 0.08)
                forge.paint(wall, "firewall_0", 1, h / 48)
                wall.fireFrame = 1
                wall.vx, wall.vy = dir * 188, 0
            end
            for side = -1, 1, 2 do
                local tick = forge.shape("px", -dir * 137, center + side * (half + 1), 11, 2, lead, 1.52, nil,
                                         {255, 213, 106}, forge.linear)
                tick.vx, tick.vy = dir * 188, 0
            end
            forge.tell("sweep", dir)
            wait(lead)
            forge.cast("release", 0, dir)
            local spent = 0
            for _ = 1, brands == false and 0 or rules.count do
                wait(rules.gap)
                forge.brand(rules.lead)
                spent = spent + rules.gap
            end
            wait(math.max(0.20, 1.55 - spent))
        end
    end

    -- Purple: trident teeth sweep two of the three rails.
    function forge.tracks(count, lanes)
        forge.setMode("purple")
        lanes = lanes or {1, -1, 0, 1, 0, -1, 1}
        local grooves = {}
        for lane = -1, 1 do grooves[#grooves + 1] = forge.guide(0, lane * 42, 276, 2, math.huge, {109, 75, 135}) end
        for i = 1, count do
            local safe = lanes[(i - 1) % #lanes + 1]
            local lead = forge.windup(i == 1 and 0.78 or 0.54, (-1) ^ i)
            forge.tell("track", safe)
            for lane = -1, 1 do
                if lane ~= safe then
                    local y = lane * 42
                    if not sparse then forge.guide(0, y, 276, 2, lead, colors.purple) end
                    for side = -1, 1, 2 do
                        local tooth = forge.shape(forgeArt .. "prong_glow0", side * 144, y, 145, 12, lead, 0.63, "trident", steel,
                            function(o, t) o.p.MoveTo(side * (143 - 142 * math.min(t / 0.32, 1)), o.y) end)
                        forge.paint(tooth, "prong", 145 / 32, 1, false, true)
                        tooth.p.sprite.rotation = side == 1 and 180 or 0
                    end
                end
            end
            wait(lead)
            forge.cast("release", 0, (-1) ^ i)
            wait(0.67)
        end
        for _, groove in ipairs(grooves) do if groove.p.isactive then groove.p.Remove() end end
    end

    -- Green: tridents thrown from four sides, faster and faster. In order, n
    -- throws a red trident from side n (1 right, 2 up, 3 left, 4 down) and -n a
    -- yellow one that appears on side n, whips round the heart and strikes
    -- from the opposite side. A pair {a, b} throws two, the second landing
    -- just after the first.
    local pairGap = ({0.45, 0.36, 0.30})[difficulty]
    function forge.honorGuard(count, order)
        forge.setMode("green")
        order = order or (count == 3 and {3, -2, 1} or {2, 1, -4, 3, 1, -2, 3, 4, -1, 3})
        for i = 1, count do
            local entry = order[(i - 1) % #order + 1]
            local tempo = count > 1 and (i - 1) / (count - 1) or 0
            -- Even the last, fastest throw leaves 0.42 s to turn the shield.
            local lead = 0.90 - 0.48 * tempo + (bait and 0.40 or 0)
            local push = 0.34 - 0.20 * tempo
            local recoil = 0.32 - 0.16 * tempo
            local rest = 0.21 - 0.14 * tempo
            -- The yellow trident takes a moment longer to read, circles round and lunges.
            local approach, whip, lunge = 0.26 - 0.06 * tempo, 0.28 - 0.05 * tempo, 0.17 - 0.04 * tempo
            bait = false
            local throws = type(entry) == "table" and entry or {entry}
            local plans, after = {}, 0
            for k, n in ipairs(throws) do
                local yellow = n < 0
                local wind = yellow and lead + 0.10 or lead
                local contact = volley.contact(wind, yellow and lunge or push, yellow, approach, whip)
                local length = volley.length(wind, yellow and lunge or push, recoil, yellow, approach, whip)
                -- Each throw of a pair lands pairGap after the one before.
                local at = k == 1 and 0 or math.max(0, plans[k - 1].at + plans[k - 1].contact + pairGap - contact)
                plans[k] = {side = math.abs(n), yellow = yellow, wind = wind, contact = contact, at = at}
                after = math.max(after, at + length)
            end
            local clock = 0
            for _, plan in ipairs(plans) do
                if plan.at > clock then wait(plan.at - clock); clock = plan.at end
                if plan.yellow then
                    volley.throw(plan.side, plan.wind, lunge, recoil, true, approach, whip)
                else
                    volley.throw(plan.side, plan.wind, push, recoil)
                end
                Audio.PlaySound("Warning_2", 0.30)
                -- Replays read the side to guard: behind a yellow trident.
                if plan.yellow then forge.tell("whip", ({3, 4, 1, 2})[plan.side])
                else forge.tell("thrust", plan.side) end
            end
            wait(after - clock + rest)
        end
    end

    -- Yellow: a rank of falling blades; shoot the white-hot one to open a passage.
    function forge.temperedVolley(count, lanes)
        forge.setMode("yellow")
        lanes = lanes or {0, -1, 1, 2, 0, -2, -1}
        for i = 1, count do
            local soft = lanes[(i - 1) % #lanes + 1]
            local lead = forge.windup(i == 1 and 0.85 or 0.68, soft)
            forge.tell("temper", soft)
            blades = {}
            for lane = -4, 4 do
                local o = forge.shape(forgeArt .. "kiln_trident", lane * 32, 65, 32, 28, lead, 1.05, "trident",
                    lane == soft and {255, 255, 255} or {180, 102, 84}, forge.linear)
                forge.paint(o, "falling_blade")
                o.vx, o.vy = 0, -143
                o.soft = lane == soft
                if o.soft then o.previewAlpha = 0.96 end
                blades[#blades + 1] = o
            end
            wait(lead)
            forge.cast("release")
            Audio.PlaySound("hammerhit", 0.3)
            wait(1.08)
        end
        blades = {}
    end

    -- Blue: jump the furnace rail, then leave the column the thrust aims at:
    -- the takeoff mark. floorsBy lists the floor for each strike ("down", "up",
    -- "left" or "right"); when it changes, the king casts first, the new floor
    -- glows and the heart falls to it.
    local function moveFloor(id)
        local rule = floors[id]
        local wall = rule.ax ~= 0 and 138 or 72
        local lead = castLead[difficulty]
        forge.tell("gravity", id)
        Audio.PlaySound("spawn", 0.40)
        local glow = forge.guide(-rule.ax * (wall - 2), -rule.ay * (wall - 2), rule.ax ~= 0 and 4 or 276,
                                 rule.ax ~= 0 and 144 or 4, lead + 0.25, colors.blue)
        glow.start, glow.duration = time + lead, 0.25
        wait(lead)
        gravity = id
        -- The heart is slammed onto its new floor and lands before the next strike.
        jumpSpeed, slamming = -600, true
        Player.sprite.rotation = rule.turn
        forge.tell("floor", id)
        Audio.PlaySound("switch", 0.45)
        local fall = rule.ax ~= 0 and 258 or 126
        wait((-600 + math.sqrt(600 * 600 + 4 * 270 * fall)) / 540 + 0.20)
    end
    function forge.hammerfall(count, floorsBy)
        forge.setMode("blue")
        for i = 1, count do
            local id = floorsBy and floorsBy[i] or "down"
            if id ~= gravity then moveFloor(id) end
            local rule = floors[id]
            local across = rule.ax ~= 0
            -- Along the floor: u. Away from it: v, from the box centre.
            local span, wall = across and 72 or 138, across and 138 or 72
            local function at(u, v) return across and v * rule.ax or u, across and u or v * rule.ay end
            local side = i % 2 == 1 and -1 or 1
            local lead = forge.windup(0.45, side)
            local mark = across and Player.y or Player.x
            local x, y = at(side * span, -(wall - 11))
            local bar = forge.shape(forgeArt .. "firewall_lip", x, y, 18, 14, lead, across and 0.80 or 1.45, "fire", white, forge.linear)
            forge.paint(bar, "rail")
            bar.p.sprite.rotation = rule.turn
            bar.vx, bar.vy = at(-side * 194, 0)
            if across then forge.guide(0, mark, 276, 2, lead + 0.88, steel)
            else forge.guide(mark, 0, 2, 144, lead + 0.88, steel) end
            forge.tell("vault", side)
            wait(lead)
            forge.cast("release", 0, side)
            wait(0.66)
            forge.tell("flash")
            Audio.PlaySound("eyeflash", 0.42)
            -- The blade crosses the box in the same time along either axis.
            x, y = at(mark, wall - 7)
            local spear = forge.shape(forgeArt .. "kiln_trident", x, y, 25, 42, 0.20, 0.39, "trident", steel, forge.linear)
            forge.paint(spear, "falling_blade")
            spear.p.sprite.rotation = rule.turn
            local speed = 418 * wall / 72
            spear.vx, spear.vy = -rule.ax * speed, -rule.ay * speed
            wait(0.87)
        end
    end

    ---------------------------------------------------------------------------
    -- Red attacks: the heart moves freely; only fire and the trident.

    -- The trident is driven into the floor three times where the heart stands.
    function forge.pillars(count, lead)
        forge.setMode(nil)
        forge.tell("red")
        local spacing = forge.breach and 22 or 16
        for i = 1, count do
            local side = i % 2 == 1 and 1 or -1
            local warn = forge.windup(lead or ({0.80, 0.68, 0.58})[difficulty], side)
            local x = clamp(Player.x, -116, 116)
            forge.tell("pillar", x)
            for j = -1, 1 do
                local at = x + j * spacing
                forge.guide(at, 0, 2, 144, warn, white)
                -- The prong waits translucent where it will strike, then bursts out of the floor.
                local p = forge.shape(forgeArt .. "prong_glow0", at, 0, 148, 6, warn, 0.42, "trident", steel,
                    function(o, t) o.p.MoveTo(o.x, -40 + 40 * math.min(1, t / 0.06)) end)
                forge.paint(p, "prong", 148 / 32, 1, false, true)
                p.p.sprite.rotation = 90
            end
            wait(warn)
            forge.cast("release", 0, side)
            Audio.PlaySound("hammerhit", 0.38)
            wait(0.30)
        end
        wait(0.25)
    end

    -- Fire falls in ten columns across the whole box; one column stays dark.
    -- gaps lists that column (0-9) for each row. Neighbouring rows move it by at
    -- most two columns, which the heart crosses before the next row arrives.
    function forge.fireRain(rows, gaps)
        forge.setMode(nil)
        forge.tell("red")
        local lead = forge.windup(0.70, 1, "fire")
        forge.tell("rain")
        local interval = ({0.66, 0.58, 0.52})[difficulty]
        -- Gold ticks on the top rim mark where the next row leaves its opening.
        local function markGap(r, life)
            if r > rows then return end
            local gap = gaps[(r - 1) % #gaps + 1]
            local half = forge.breach and 42 or 14
            for _, side in ipairs({-1, 1}) do
                local tick = forge.guide(-126 + 28 * gap + side * half, 66, 3, 10, life, colors.yellow)
                tick.previewAlpha, tick.liveAlpha = 0.9, 0.9
            end
        end
        markGap(1, lead)
        wait(lead)
        forge.cast("release", 0, 1)
        local speed = ({150, 175, 200})[difficulty]
        for r = 1, rows do
            markGap(r + 1, interval)
            local gap = gaps[(r - 1) % #gaps + 1]
            for column = 0, 9 do
                if math.abs(column - gap) > (forge.breach and 1 or 0) then
                    local o = forge.place(emberArt[1], -126 + 28 * column, 84, 0, 1.25, forge.linear, "fire")
                    o.p.sprite.SetAnimation(emberArt, 0.09)
                    o.p.sprite.Scale(1.15, 1.15)
                    o.p.ppcollision = true
                    o.vx, o.vy = 0, -speed
                end
            end
            Audio.PlaySound("bwoar", 0.18)
            wait(interval)
        end
        wait(0.9)
    end

    -- As in phase one: the king sinks into a dark silhouette, his eye flashes
    -- cyan (stand still) or orange (keep moving), he lifts the trident and his
    -- swing sweeps a crescent of that colour over the whole box.
    function forge.stroke(still)
        local kind = still and "still" or "move"
        local teal, amber = {79, 225, 249}, {255, 161, 53}
        local side = strokeSide
        strokeSide = -strokeSide
        local stroke = forge.place("px", 0, 0, 0.52, 0.10, nil, "trident")
        stroke.p.sprite.Scale(276, 144)
        stroke.p.SetVar("barrierStroke", kind)
        stroke.previewAlpha, stroke.liveAlpha = 0, 0
        for _, edge in ipairs({{0, 70.5, 276, 3}, {0, -70.5, 276, 3}, {-136.5, 0, 3, 144}, {136.5, 0, 3, 144}}) do
            local rim = forge.place("px", edge[1], edge[2], 0.52, 0.10)
            rim.p.sprite.Scale(edge[3], edge[4])
            rim.p.sprite.color32 = still and teal or amber
            rim.previewAlpha, rim.liveAlpha = 0, 1
        end
        -- The swing lands in the frame the stroke goes live.
        local strike = forge.place("empty", 0, 0, 0.52, 0.2, function(o)
            if o.struck then return end
            o.struck = true
            forge.cast("release", 0, side)
            swing.strike(kind, side, 0.30)
        end)
        strike.previewAlpha, strike.liveAlpha = 0, 0
        forge.cast("windup", 0.52, side)
        forge.tell(kind)
        Audio.PlaySound("eyeflash", 0.45)
        wait(0.65)
    end

    ---------------------------------------------------------------------------
    local function fireShot()
        local o = forge.place(art .. "spark", Player.x, Player.y + 6, 0, 0.65)
        o.motion = function(b, t)
            local y = b.y + 300 * t
            b.p.MoveTo(b.x, y)
            for _, blade in ipairs(blades) do
                if blade.p.isactive and math.abs(b.x - blade.p.x) <= 16 and
                    (b.previousY or b.y) <= blade.p.y + 16 and y >= blade.p.y - 16 then
                    if blade.soft then blade.p.Remove(); Audio.PlaySound("dang", 0.33) end
                    b.p.Remove()
                    break
                end
            end
            b.previousY = y
        end
        Audio.PlaySound("toss", 0.14)
    end

    local strike

    local function updateControls(dt)
        local dx = (held("Right") and 1 or 0) - (held("Left") and 1 or 0)
        if mode == "green" then
            facing = guard.direction(facing)
            guard.update(dt, facing)
            local blocked = volley.update(facing)
            if blocked then
                guard.block(blocked)
                Audio.PlaySound("dang", 0.45)
                forge.tell("blocked", blocked)
            end
        elseif mode == "purple" then
            if Input.Up == 1 then rail = math.min(1, rail + 1) end
            if Input.Down == 1 then rail = math.max(-1, rail - 1) end
            Player.MoveTo(clamp(Player.x + dx * Player.speed * dt, -129, 129),
                Player.y + clamp(rail * 42 - Player.y, -270 * dt, 270 * dt), true)
        elseif mode == "cyan" then
            dashFx.update(dt)
            if soulAction.pressed() and time >= dashReady then
                local dy = (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
                if dx == 0 and dy == 0 then dx = dashDefault end
                local length = math.sqrt(dx * dx + dy * dy)
                dashX, dashY = dx / length, dy / length
                -- The dash keeps its real length and recharge under rime.
                dashEnd, dashReady = time + 0.19 * pace, time + 0.62 * pace
                dashFx.start()
            end
            Player.SetControlOverride(time < dashEnd)
            if time < dashEnd then
                local fromX, fromY = Player.absx, Player.absy
                Player.MoveTo(clamp(Player.x + dashX * 290 * dt, -129, 129), clamp(Player.y + dashY * 290 * dt, -63, 63), true)
                dashFx.trace(fromX, fromY)
            end
        elseif mode == "orange" then
            slider.update(dt)
        elseif mode == "yellow" then
            if soulAction.held() and time >= fireReady then fireShot(); fireReady = time + 0.17 * pace end
        elseif mode == "blue" then
            -- v: height above the floor's side of the box; u: along the floor.
            local rule = floors[gravity]
            local across = rule.ax ~= 0
            local reach = across and 129 or 63
            local v = across and Player.x * rule.ax or Player.y * rule.ay
            if v <= -reach + 0.2 and Input[rule.jump] == 1 then jumpSpeed = 238 end
            jumpSpeed = jumpSpeed - 540 * dt
            v = clamp(v + jumpSpeed * dt, -reach, reach)
            if v == -reach then
                jumpSpeed = math.max(0, jumpSpeed)
                if slamming then
                    slamming = false
                    Audio.PlaySound("hammerhit", 0.30)
                    Misc.ShakeScreen(10, 3, true)
                end
            end
            if across then
                local dy = (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
                Player.MoveTo(v * rule.ax, clamp(Player.y + dy * Player.speed * dt, -63, 63), true)
            else
                Player.MoveTo(clamp(Player.x + dx * Player.speed * dt, -129, 129), v * rule.ay, true)
            end
        end
    end

    -- Returns false while a SOUL lesson holds the fight.
    function forge.update(dt)
        if lesson then
            if lesson.update() then
                lesson = nil
                Encounter.phaseTwoLesson = false
            end
            return false
        end
        time = time + dt * pace
        return true
    end

    function forge.step(dt)
        updateControls(dt)
        for i = #objects, 1, -1 do
            local o = objects[i]
            local t = time - o.start
            if o.fireFrame and o.p.isactive then
                local frame = 1 + math.floor(time / 0.08) % #firewalls
                if frame ~= o.fireFrame then
                    o.p.sprite.shader.SetTexture("attackInk", firewalls[frame])
                    o.fireFrame = frame
                end
            end
            if not o.p.isactive or t >= o.duration then
                if o.p.isactive then o.p.Remove() end
                table.remove(objects, i)
            elseif t >= 0 then
                look.see(o)
                if not o.live then
                    o.live = true
                    o.p.SetVar("danger", o.danger)
                    o.p.sprite.alpha = o.liveAlpha or 1
                    look.live(o)
                end
                if o.motion then o.motion(o, t) end
                look.shine(o, time)
            else
                look.see(o)
                if o.previewMotion then o.previewMotion(o) end
                -- The same steady, outlined preview as phase 2 (Libraries/AttackLook.lua).
                o.p.sprite.alpha = o.previewAlpha or AttackLook.previewAlpha(t)
                look.preview(o)
            end
        end
        look.update(dt)
    end

    function forge.onHit(p)
        if time < shieldUntil then return end
        local danger = p.GetVar("danger")
        if not danger or Player.isHurting or Player.debugInvincible then return end
        local stroke = p.GetVar("barrierStroke")
        if (stroke == "still" and not Player.isMoving) or (stroke == "move" and Player.isMoving) then return end
        if p.GetVar("dashFront") and time < dashEnd then
            dashFx.passFire()
            return
        end
        if chainCharges > 0 then
            -- Chain Break: the hit and the hazards round the heart break, then a short shield.
            chainCharges = chainCharges - 1
            shieldUntil = time + 0.75
            for _, o in ipairs(objects) do
                if o.danger and o.p.isactive and
                   (o.p == p or (o.p.x - Player.x) ^ 2 + (o.p.y - Player.y) ^ 2 <= chainRadius ^ 2) then o.p.Remove() end
            end
            Audio.PlaySound("dang", 0.48)
            return
        end
        strike(danger == "trident")
    end
    strike = function(spear)
        local base = spear and 18 or 13
        local recovery = 0.62
        local amount = Encounter.Call("ResolveAsgoreMagicHit", {spear and "red" or "fire", base, spear})
        local before = Player.hp
        Player.Hurt(amount, recovery, false, true)
        if Player.isHurting then
            Encounter.Call("AddAsgoreHate", {recovery, spear and "trident" or "fire", amount / base})
            if not spear and Player.hp < before then Encounter.Call("IgnitePlayer") end
        end
    end

    function forge.cleanup()
        if lesson then
            lesson.remove()
            lesson = nil
            Encounter.phaseTwoLesson = false
        end
        forge.setMode(nil)
        for _, o in ipairs(objects) do if o.p.isactive then o.p.Remove() end end
        objects = {}
        swing.clear()
    end
    return forge
end
