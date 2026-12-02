local dealDamage = require "AsgoreDamage"
local tier = Encounter.attackTier or 5
local settings = ({
    { trails = 2, windup = 0.82, step = 0.100, burn = 0.55, rest = 0.48,
      shots = {0.80}, aimTime = 0.70, shotSpeed = 155 },
    { trails = 2, windup = 0.64, step = 0.076, burn = 0.76, rest = -0.5,
      shots = {0.60, 1.65}, aimTime = 0.55, shotSpeed = 192, leadTime = 0.28 },
    { trails = 3, windup = 0.50, step = 0.054, burn = 1.05, rest = -1.60,
      shots = {0.45, 1.28, 2.18}, aimTime = 0.43, shotSpeed = 240, leadTime = 0.44, crossfire = true },
    { trails = 3, windup = 0.46, step = 0.048, burn = 1.25, rest = -1.70, pincerEvery = 2,
      shots = {0.40, 1.08, 1.78, 2.48}, aimTime = 0.40, shotSpeed = 260, leadTime = 0.56, crossfire = true },
    { trails = 4, windup = 0.42, step = 0.042, burn = 1.40, rest = -1.85, pincerEvery = 1,
      shots = {0.34, 0.92, 1.50, 2.08, 2.66}, aimTime = 0.36, shotSpeed = 280, leadTime = 0.68, crossfire = true }
})[tier]
local gateSpeeds = {104, 119, 136, 152, 165}
local gateWidths = {72, 64, 58, 52, 48}
local gateWarnings = {1.02, 0.94, 0.87, 0.80, 0.74}
local gates, secondGateAt, secondAcrossX = {}, nil, nil
local recordingTime, spacing, coolingTime = 3, 10, 0.18
local flames = {"firebullet0", "firebullet1"}
local marks, recording = {}, nil
local elapsed, nextTrail, count = 0, 0.35, 0
local recordUntil, strikeAt, phase
local bolts, nextShot, side = {}, 1, -1
local followUpAt
local lastPlayerX, lastPlayerY = Player.x, Player.y
Encounter.wavetimer = math.huge
Arena.Resize(204, 148)
Arena.MoveTo(Arena.x, Arena.y - 12, true, false)

local function leaveEmber()
    local last = recording[#recording]
    if last and (Player.x - last.x)^2 + (Player.y - last.y)^2 < spacing^2 then return end
    local shot = CreateProjectile(flames[1], Player.x, Player.y, "ArenaClipped")
    shot.sprite.SetAnimation(flames, 0.12)
    shot.sprite.Scale(0.55, 0.25)
    shot.SetVar("type", "ember")
    local mark = {shot = shot, x = shot.x, y = shot.y, born = elapsed}
    recording[#recording + 1] = mark
    marks[#marks + 1] = mark
end

local function beginTrail()
    count = count + 1
    phase, recording, recordUntil = "record", {}, elapsed + recordingTime
    nextShot = 1
    Encounter.Call("SetAsgoreTrailGesture", "record")
    Audio.PlaySound("trident_pickup", 0.55)
end

local function aimBolt(vertical, leadTime)
    -- Alternate arena edges and use the far half vertically, even if the soul
    -- is pressed against the firing edge. Lock the direction when the dots appear.
    local x = side * (Arena.width / 2 - 8)
    local y = (Player.y >= 0 and -1 or 1) * Arena.height * 0.36
    if vertical then
        x = (Player.x >= 0 and -1 or 1) * Arena.width * 0.36
        y = (Player.y >= 0 and -1 or 1) * (Arena.height / 2 - 8)
    else
        side = -side
    end
    local tx, ty = Player.x, Player.y
    if leadTime and Time.dt > 0 then
        local reach = leadTime / Time.dt
        local limitX, limitY = Arena.width / 2 - 8, Arena.height / 2 - 8
        tx = math.max(-limitX, math.min(limitX, tx + (tx - lastPlayerX) * reach))
        ty = math.max(-limitY, math.min(limitY, ty + (ty - lastPlayerY) * reach))
    end
    -- A projected target can land on the emitter when the soul turns near an edge.
    if tx == x and ty == y then tx, ty = Player.x, Player.y end
    local dx, dy = tx - x, ty - y
    local distance = math.sqrt(dx * dx + dy * dy)
    dx, dy = dx / distance, dy / distance
    local shot = CreateProjectile("hitbox_fire", x, y, "ArenaClipped")
    shot.SetVar("type", "aim")
    shot.sprite.SetAnimation(flames, 0.09)
    shot.sprite.color = {1, 0.68, 0.24}
    shot.sprite.Scale(0.55, 0.55)
    local dots = {}
    for i = 1, 4 do
        local dot = CreateSprite("px", "ArenaClipped")
        dot.SetParent(shot.sprite)
        dot.SetAnchor(0.5, 0.5)
        dot.MoveTo(dx * i * 8, dy * i * 8)
        dot.Scale(3, 3)
        dot.color = {1, 0.82, 0.42}
        dots[i] = dot
    end
    bolts[#bolts + 1] = {shot = shot, dx = dx, dy = dy, launch = elapsed + settings.aimTime, dots = dots}
end

local function updateBolts()
    for i = #bolts, 1, -1 do
        local bolt = bolts[i]
        local shot = bolt.shot
        if elapsed >= bolt.launch then
            if bolt.dots then
                for _, dot in ipairs(bolt.dots) do dot.Remove() end
                bolt.dots = nil
                shot.SetVar("type", "aimed_fire")
                shot.sprite.Scale(0.8, 0.8)
                shot.sprite.color = {1, 1, 1}
                Audio.PlaySound("toss", 0.5)
            end
            local step = settings.shotSpeed * math.min(Time.dt, elapsed - bolt.launch)
            shot.Move(bolt.dx * step, bolt.dy * step)
            if math.abs(shot.x) > Arena.width / 2 + 8 or math.abs(shot.y) > Arena.height / 2 + 8 then
                shot.Remove()
                table.remove(bolts, i)
            end
        end
    end
end

-- Warn on the far rim. The opening locks here and travels straight across the arena.
local function warnGate(acrossX)
    local halfSpan = (acrossX and Arena.width or Arena.height) / 2
    local depth = (acrossX and Arena.height or Arena.width) / 2
    local along = acrossX and Player.x or Player.y
    local advance = (acrossX and Player.y or Player.x) >= 0 and 1 or -1
    local halfGap = gateWidths[tier] / 2
    local limit = halfSpan - halfGap - 7
    local gap = math.max(-limit, math.min(limit, along + (along >= 0 and -27 or 27)))
    local row = {acrossX = acrossX, advance = advance, depth = depth, pieces = {}, launch = elapsed + gateWarnings[tier]}
    for offset = -halfSpan + 2, halfSpan, 9 do
        if math.abs(offset - gap) >= halfGap then
            local edge = -advance * (depth - 4)
            local shot = CreateProjectile("asgore_phase1/attack/forge/fire0", acrossX and offset or edge,
                                          acrossX and edge or offset, "ArenaClipped")
            shot.sprite.SetAnimation({"asgore_phase1/attack/forge/fire0", "asgore_phase1/attack/forge/fire1",
                                      "asgore_phase1/attack/forge/fire2", "asgore_phase1/attack/forge/fire3"}, 0.085)
            shot.sprite.Scale(0.72, 0.72)
            shot.sprite.alpha = 0.55
            shot.sprite.color = {1, 0.78, 0.32}
            shot.SetVar("type", "gate_warning")
            row.pieces[#row.pieces + 1] = shot
        end
    end
    gates[#gates + 1] = row
    Audio.PlaySound("Warning", 0.45)
end

local function updateGates()
    if secondGateAt and elapsed >= secondGateAt then
        warnGate(secondAcrossX)
        secondGateAt = nil
    end
    for i = #gates, 1, -1 do
        local row = gates[i]
        local age = elapsed - row.launch
        if age >= 0 then
            local distance = age * gateSpeeds[tier]
            local expired = distance > 2 * row.depth + 12
            local position = row.advance * (distance - row.depth + 4)
            for _, shot in ipairs(row.pieces) do
                if expired then shot.Remove()
                else
                    if not row.hot then
                        shot.SetVar("type", "gate_fire")
                        shot.sprite.color = {1, 1, 1}
                        shot.sprite.alpha = 1
                    end
                    if row.acrossX then shot.y = position else shot.x = position end
                end
            end
            row.hot = true
            if expired then table.remove(gates, i) end
        end
    end
end

local function armTrail()
    strikeAt = elapsed + settings.windup
    phase = "windup"
    Encounter.Call("SetAsgoreTrailGesture", {"windup", settings.windup})
    Audio.PlaySound("Warning", 0.65)
    if tier >= 2 or count == settings.trails then
        local acrossX = tier < 3 or count % 2 == 1
        warnGate(acrossX)
        if tier == 5 or (tier == 4 and count % 2 == 0) then
            secondAcrossX = not acrossX
            local travel = (acrossX and Arena.height or Arena.width) / gateSpeeds[tier]
            secondGateAt = elapsed + gateWarnings[tier] + travel
        end
    end
    local pincer = settings.pincerEvery and count % settings.pincerEvery == 0
    local lastIgnition = strikeAt
    for i, mark in ipairs(recording) do
        local steps = pincer and math.min(i - 1, #recording - i) or i - 1
        mark.ignition = strikeAt + steps * settings.step
        lastIgnition = math.max(lastIgnition, mark.ignition)
    end
    nextTrail = math.max(strikeAt + 0.65, lastIgnition + settings.burn + settings.rest)
    recording = nil
end

function Update()
    elapsed = elapsed + Time.dt
    if not phase and count < settings.trails and elapsed >= nextTrail then beginTrail() end
    if phase == "record" then
        leaveEmber()
        local shotTime = settings.shots[nextShot]
        if shotTime and elapsed >= recordUntil - recordingTime + shotTime then
            aimBolt(false, nextShot % 2 == 0 and settings.leadTime)
            nextShot = nextShot + 1
        end
        if elapsed >= recordUntil then armTrail() end
    elseif phase == "windup" and elapsed >= strikeAt then
        phase = nil
        Encounter.Call("SetAsgoreTrailGesture", "strike")
        Audio.PlaySound("hammerhit", 0.8)
        Misc.ShakeScreen(4, 2, false)
        aimBolt()
        if settings.crossfire then
            aimBolt(true)
            followUpAt = elapsed + 0.72
        end
    end
    if followUpAt and elapsed >= followUpAt then
        aimBolt()
        followUpAt = nil
    end

    for i = #marks, 1, -1 do
        local mark = marks[i]
        local shot = mark.shot
        local age = mark.ignition and elapsed - mark.ignition
        if not age or age < -0.22 then
            local glow = 0.5 + 0.5 * math.cos((elapsed - mark.born) * 9)
            shot.sprite.color = {0.72 + glow * 0.22, 0.19 + glow * 0.16, 0.08}
        elseif age < 0 then
            shot.sprite.color = {1, 0.72, 0.24}
            shot.sprite.yscale = 0.25 + 0.2 * (1 + age / 0.22)
        elseif age < settings.burn then
            if not mark.burning then
                mark.burning = true
                shot.SetVar("type", "fire")
                shot.sprite.color = {1, 1, 1}
            end
            shot.sprite.Scale(0.8, 0.85 + 0.15 * math.sin(age * 21))
        elseif age < settings.burn + coolingTime then
            shot.SetVar("type", "ash")
            local fade = 1 - (age - settings.burn) / coolingTime
            shot.sprite.color = {0.64, 0.28, 0.16}
            shot.sprite.Scale(0.65, 0.2 + 0.45 * fade)
            shot.sprite.alpha = fade
        else
            shot.Remove()
            table.remove(marks, i)
        end
    end
    updateBolts()
    updateGates()
    lastPlayerX, lastPlayerY = Player.x, Player.y
    if count == settings.trails and not phase and not followUpAt and #marks == 0 and #bolts == 0 and #gates == 0 and not secondGateAt then EndWave() end
end

function OnHit(shot)
    local kind = shot.GetVar("type")
    if kind == "fire" or kind == "aimed_fire" or kind == "gate_fire" then dealDamage("fire") end
end

function EndingWave()
    Encounter.Call("SetAsgoreTrailGesture", "clear")
end
