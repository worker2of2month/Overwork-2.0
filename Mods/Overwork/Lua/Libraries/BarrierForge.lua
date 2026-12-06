-- Shared rules of the barrier forge: the 276 x 144 box, the king's projectiles,
-- the six SOUL disciplines and how a hit is resolved. Waves drive it from a
-- coroutine, so every attack below may call forge.wait.
--
-- SOUL disciplines (the same rules Chara explains in SoulLessons):
--   cyan    Z with an arrow dashes through anything marked dashFront
--   orange  orange fronts spare a moving heart; a heart that rests too long scorches
--   purple  the heart rides three rails; Up and Down change rail
--   green   the heart is held in a small box and turns a shield with the arrows
--   yellow  holding Z shoots; only the white-hot blade breaks
--   blue    gravity; Up jumps, Z parries the trident that flashes cyan
local forgeArt = "asgore_phase1/attack/forge/"
local art = "asgore_phase3/attacks/"
local emberArt = {"asgore_phase2/strikes/ember0", "asgore_phase2/strikes/ember1", "asgore_phase2/strikes/ember2"}
local firewalls = {art .. "firewall_0", art .. "firewall_1", art .. "firewall_2"}
local colors = {cyan = {87, 229, 253}, orange = {255, 150, 46}, purple = {203, 110, 255},
    green = {93, 238, 126}, yellow = {255, 226, 73}, blue = {37, 89, 255}}
local steel, white = {170, 188, 220}, {255, 247, 193}

local function held(key) return (Input[key] or 0) > 0 end
local function clamp(n, a, b) return math.max(a, math.min(b, n)) end

return function(options)
    local forge = {colors = colors, steel = steel, white = white, art = art, forgeArt = forgeArt, emberArt = emberArt}
    local difficulty = options.difficulty or 3
    local sparse = not require("Telegraphs").detailed -- the same guides on every difficulty
    local dashFx = require("SoulDashFeedback")()
    local lessons = require("SoulLessons")
    local objects, blades = {}, {}
    local time = 0
    local mode, guard, rail, facing, jumpSpeed, parryUntil, parryReady, guardShot
    local volley, beforeVolley, heat, lesson
    local dashEnd, dashReady, dashX, dashY, dashDefault, fireReady = 0, 0, 0, 0, -1, 0
    local oldColor = Player.sprite.color
    local heatLimit = ({0.85, 0.62, 0.46})[difficulty]
    local ward, quenchedUntil = options.spell, -1
    local bait = options.bait
    local wait = coroutine.yield
    local swing, strokeSide = require("ColoredSwing"), 1
    forge.wait, forge.difficulty, forge.breach = wait, difficulty, options.spell == "breach"
    function forge.now() return time end
    function forge.mode() return mode end

    function forge.tell(id, value)
        Encounter.Call("BarrierTell", {id, value or 0})
    end
    function forge.cast(action, seconds, side)
        Encounter.Call("PhaseTwoSpear", {action, seconds or 0, side == -1 and "cutLeft" or "cutRight"})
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
            for _, ember in ipairs(heat.embers) do ember.Remove() end
            heat = nil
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
        Player.SetControlOverride(id == "purple" or id == "green" or id == "blue")
        Player.sprite.color = oldColor
        if id then Player.sprite.color32 = colors[id] end
        forge.tell(id or "clear")
        if id == "green" then
            beforeVolley = {x = Arena.x, y = Arena.y, w = Arena.width, h = Arena.height, soulX = Player.x, soulY = Player.y}
            Arena.MoveToAndResize(320, 136, 92, 92, true, true)
            Player.MoveTo(0, 0, true)
            facing = 2
            volley = require("BarrierTridentVolley")()
            guard = require("GreenSoulGuard")()
        elseif id == "purple" then
            rail = clamp(math.floor(Player.y / 42 + 0.5), -1, 1)
        elseif id == "blue" then
            jumpSpeed, parryUntil, parryReady, guardShot = 0, -1, 0, nil
        elseif id == "cyan" then
            Audio.PlaySound("soul_cyan_on", 0.55)
        elseif id == "orange" then
            heat = {value = -0.30, x = Player.x, y = Player.y, moving = false, embers = {}}
            for i = 1, 6 do
                local ember = CreateSprite(emberArt[1], "ArenaClipped")
                ember.SetAnimation(emberArt, 0.10)
                ember.Scale(0.55, 0.55)
                ember.alpha = 0
                heat.embers[i] = ember
            end
        end
        -- Chara stops the fight the first time this SOUL appears.
        local lessonId = id == "yellow" and "yellow_barrier" or id
        if id and lessons.pending(lessonId) then
            lesson = lessons.show(lessonId, id == "purple" or id == "green" or id == "blue")
            Encounter.phaseTwoLesson = true
            wait(0)
            if heat then heat.value, heat.x, heat.y = -0.30, Player.x, Player.y end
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
        if ward ~= "anchor" then
            Player.SetControlOverride(true)
            forge.place("empty", Player.x, Player.y, 0, 0.32, function(o, t)
                local remaining = 1 - math.min(1, t / 0.30)
                Player.MoveTo(o.x * remaining * remaining, o.y * remaining * remaining, true)
            end)
            wait(0.33)
            Player.MoveTo(0, 0, true)
            Player.SetControlOverride(false)
        end
    end

    ---------------------------------------------------------------------------
    -- SOUL attacks. Each takes a strike count and runs inside the wave coroutine.

    -- Cyan: teeth through the floor under the heart, then a cyan front to dash through.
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
            local front = forge.shape("px", -dir * 136, 0, 6, 144, lead + 0.12, 0.96, "trident", colors.cyan, forge.linear)
            front.vx, front.vy = dir * 284, 0
            front.liveAlpha = 0.92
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

    -- Orange: incandescent fronts spare a moving heart; brands punish a careless path.
    function forge.bellows(count, brands)
        forge.setMode("orange")
        local rules = ({{count = 2, lead = 0.66, gap = 0.48}, {count = 2, lead = 0.58, gap = 0.42},
                        {count = 3, lead = 0.50, gap = 0.36}})[difficulty]
        for i = 1, count do
            local dir = i % 2 == 1 and 1 or -1
            local lead = forge.windup(0.55, dir)
            local wall = forge.shape(forgeArt .. "firewall_strip0", -dir * 137, 0, 9, 144, lead, 1.52, "fire", white, forge.linear)
            wall.p.sprite.SetAnimation({forgeArt .. "firewall_strip0", forgeArt .. "firewall_strip1", forgeArt .. "firewall_strip2"}, 0.08)
            forge.paint(wall, "firewall_0", 1, 3)
            wall.fireFrame = 1
            wall.vx, wall.vy = dir * 188, 0
            wall.p.SetVar("orangeFront", true)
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

    -- Green: tridents thrown from four sides, faster and faster.
    function forge.honorGuard(count, order)
        forge.setMode("green")
        order = order or (count == 3 and {3, 2, 1} or {2, 1, 4, 3, 1, 2, 3, 4, 1, 3})
        for i = 1, count do
            local side = order[(i - 1) % #order + 1]
            local tempo = count > 1 and (i - 1) / (count - 1) or 0
            -- Even the last, fastest throw leaves 0.42 s to turn the shield.
            local lead = 0.90 - 0.48 * tempo + (bait and 0.40 or 0)
            local push = 0.34 - 0.20 * tempo
            local recoil = 0.32 - 0.16 * tempo
            local rest = 0.21 - 0.14 * tempo
            bait = false
            volley.prepare(side, time, lead, push, recoil)
            Audio.PlaySound("Warning_2", 0.30)
            forge.tell("thrust", side)
            wait(lead)
            Audio.PlaySound("toss", 0.30)
            wait(push + recoil + rest)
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

    -- Blue: jump the furnace rail, then parry the thrust aimed at the takeoff mark.
    function forge.hammerfall(count)
        forge.setMode("blue")
        for i = 1, count do
            local side = i % 2 == 1 and -1 or 1
            local lead = forge.windup(0.45, side)
            local x = Player.x
            local bar = forge.shape(forgeArt .. "firewall_lip", side * 138, -61, 18, 14, lead, 1.45, "fire", white, forge.linear)
            forge.paint(bar, "rail")
            bar.vx, bar.vy = -side * 194, 0
            forge.guide(x, 0, 2, 144, lead + 0.88, steel)
            forge.tell("vault", side)
            wait(lead)
            forge.cast("release", 0, side)
            wait(0.66)
            forge.tell("flash")
            Audio.PlaySound("eyeflash", 0.42)
            local spear = forge.shape(forgeArt .. "kiln_trident", x, 65, 25, 42, 0.20, 0.39, "trident", colors.cyan, forge.linear)
            forge.paint(spear, "falling_blade")
            spear.vx, spear.vy = 0, -418
            spear.p.SetVar("parryable", true)
            guardShot = spear
            wait(0.61)
            guardShot = nil
            wait(0.26)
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
    local function updateHeat(dt)
        local moved = math.abs(Player.x - heat.x) > 0.01 or math.abs(Player.y - heat.y) > 0.01
        heat.x, heat.y, heat.moving = Player.x, Player.y, moved
        if moved then
            if heat.value > 0 then heat.value = math.max(0, heat.value - 2 * dt) end
        else
            heat.value = heat.value + dt
        end
        local f = clamp(heat.value / heatLimit, 0, 1)
        if f >= 0.5 and not heat.warned then
            heat.warned = true
            Audio.PlaySound("Warning", 0.20)
        elseif f < 0.25 then
            heat.warned = false
        end
        local o, w = colors.orange, {255, 244, 214}
        Player.sprite.color32 = {o[1] + (w[1] - o[1]) * f, o[2] + (w[2] - o[2]) * f, o[3] + (w[3] - o[3]) * f}
        local radius = 19 - 11 * f
        for i, ember in ipairs(heat.embers) do
            local angle = i * math.pi / 3 + time * 2.4
            ember.MoveToAbs(Player.absx + radius * math.cos(angle), Player.absy + radius * math.sin(angle))
            ember.alpha = 0.9 * f
        end
        if heat.value >= heatLimit then
            heat.value = 0
            if not Player.isHurting and not Player.debugInvincible then
                -- The scorch is an ordinary fire hit, so the wards and replay hooks treat it like one.
                local p = CreateProjectile("px", Player.x, Player.y, "ArenaClipped")
                p.sprite.alpha = 0
                p.SetVar("danger", "fire")
                p.SetVar("heat", true)
                local hit = OnHit or forge.onHit
                hit(p)
                if p.isactive then p.Remove() end
            end
        end
    end

    local function updateControls(dt)
        local dx = (held("Right") and 1 or 0) - (held("Left") and 1 or 0)
        if mode == "green" then
            facing = guard.direction(facing)
            guard.update(dt, facing)
            if volley.update(time, facing) then
                guard.block(facing)
                Audio.PlaySound("dang", 0.45)
                forge.tell("blocked", facing)
            end
        elseif mode == "purple" then
            if Input.Up == 1 then rail = math.min(1, rail + 1) end
            if Input.Down == 1 then rail = math.max(-1, rail - 1) end
            Player.MoveTo(clamp(Player.x + dx * Player.speed * dt, -129, 129),
                Player.y + clamp(rail * 42 - Player.y, -270 * dt, 270 * dt), true)
        elseif mode == "cyan" then
            dashFx.update(dt)
            if Input.Confirm == 1 and time >= dashReady then
                local dy = (held("Up") and 1 or 0) - (held("Down") and 1 or 0)
                if dx == 0 and dy == 0 then dx = dashDefault end
                local length = math.sqrt(dx * dx + dy * dy)
                dashX, dashY = dx / length, dy / length
                dashEnd, dashReady = time + 0.19, time + 0.62
                dashFx.start()
            end
            Player.SetControlOverride(time < dashEnd)
            if time < dashEnd then
                local fromX, fromY = Player.absx, Player.absy
                Player.MoveTo(clamp(Player.x + dashX * 290 * dt, -129, 129), clamp(Player.y + dashY * 290 * dt, -63, 63), true)
                dashFx.trace(fromX, fromY)
            end
        elseif mode == "orange" then
            updateHeat(dt)
        elseif mode == "yellow" then
            if held("Confirm") and time >= fireReady then fireShot(); fireReady = time + 0.17 end
        elseif mode == "blue" then
            if Player.y <= -62.8 and Input.Up == 1 then jumpSpeed = 238 end
            jumpSpeed = jumpSpeed - 540 * dt
            local y = math.max(-63, Player.y + jumpSpeed * dt)
            if y == -63 then jumpSpeed = 0 end
            Player.MoveTo(clamp(Player.x + dx * Player.speed * dt, -129, 129), y, true)
            if Input.Confirm == 1 and time >= parryReady then
                parryUntil, parryReady = time + 0.18, time + 0.53
                if guardShot and guardShot.p.isactive and time >= guardShot.start - 0.18 then
                    guardShot.p.Remove()
                    Audio.PlaySound("dang", 0.45)
                end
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
        time = time + dt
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
                if not o.live then
                    o.live = true
                    o.p.SetVar("danger", o.danger)
                    o.p.sprite.alpha = o.liveAlpha or 1
                end
                if o.motion then o.motion(o, t) end
            else
                if o.previewMotion then o.previewMotion(o) end
                o.p.sprite.alpha = o.previewAlpha or (0.36 + 0.18 * math.abs(math.sin(t * 8)))
            end
        end
    end

    function forge.onHit(p)
        local danger = p.GetVar("danger")
        if not danger or Player.isHurting or Player.debugInvincible then return end
        local stroke = p.GetVar("barrierStroke")
        if (stroke == "still" and not Player.isMoving) or (stroke == "move" and Player.isMoving) then return end
        if p.GetVar("dashFront") and time < dashEnd then
            dashFx.passFire()
            return
        end
        if p.GetVar("orangeFront") and heat and heat.moving then return end
        if p.GetVar("parryable") and time < parryUntil then p.Remove(); return end
        if danger == "fire" and time < quenchedUntil then return end
        if ward == "scorch" and danger == "fire" then
            ward = nil
            quenchedUntil = time + 0.23
            for _, o in ipairs(objects) do
                if o.danger == "fire" and o.p.isactive and
                   (o.p == p or (o.p.x - Player.x) ^ 2 + (o.p.y - Player.y) ^ 2 <= 38 ^ 2) then o.p.Remove() end
            end
            Audio.PlaySound("blink", 0.45)
            return
        end
        if ward == "chain" then
            ward = nil
            forge.clearVolleys()
            if p.isactive then p.Remove() end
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
