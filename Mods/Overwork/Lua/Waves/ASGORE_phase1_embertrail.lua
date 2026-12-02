local dealDamage = require "AsgoreDamage"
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
})[Encounter.attackTier or 5]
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
                shot.sprite.color = {1, 0.95, 0.8}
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

local function armTrail()
    strikeAt = elapsed + settings.windup
    phase = "windup"
    Encounter.Call("SetAsgoreTrailGesture", {"windup", settings.windup})
    Audio.PlaySound("Warning", 0.65)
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
                shot.sprite.color = {1, 0.9, 0.60}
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
    lastPlayerX, lastPlayerY = Player.x, Player.y
    if count == settings.trails and not phase and not followUpAt and #marks == 0 and #bolts == 0 then EndWave() end
end

function OnHit(shot)
    local kind = shot.GetVar("type")
    if kind == "fire" or kind == "aimed_fire" then dealDamage("fire") end
end

function EndingWave()
    Encounter.Call("SetAsgoreTrailGesture", "clear")
end
