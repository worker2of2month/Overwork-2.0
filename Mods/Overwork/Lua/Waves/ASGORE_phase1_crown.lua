local dealDamage = require "AsgoreDamage"
local tier = Encounter.attackTier or 1
local warning = 1.05 - 0.08 * tier
local speed = 42 + 7 * tier
local master = tier == 5
local solidRings
local white, liveRing, dimRing = {1, 1, 1}, {0.82, 0.82, 0.82}, {0.43, 0.43, 0.43}
local halfGap = math.rad(({36, 35, 32, 29, 25})[tier])
local rounds = tier >= 3 and 4 or 3
local fire = {"asgore_phase1/attack/forge/fire0", "asgore_phase1/attack/forge/fire1",
              "asgore_phase1/attack/forge/fire2", "asgore_phase1/attack/forge/fire3"}
local rings = {}
local round, clock = 0, 0
local centerX, centerY, lastRadius, lastDelay
Arena.Resize(216, 152)
Encounter.wavetimer = math.huge

local function addRing(radius, opening, delay, twist)
    lastRadius, lastDelay = radius, delay or 0
    local arc = 2 * math.pi - 2 * halfGap
    local count = math.ceil(radius * arc / 8)
    local pieces = {}
    for i = 0, count do
        local angle = opening + halfGap + arc * i / count
        local dx, dy = math.cos(angle), math.sin(angle)
        local rim = i == 0 or i == count
        local shot = CreateProjectile(fire[1], centerX + radius * dx, centerY + radius * dy, "ArenaClipped")
        shot.sprite.SetAnimation(fire, 0.095)
        shot.sprite.Scale(0.55, 0.55)
        shot.sprite.color = rim and white or (solidRings and liveRing or dimRing)
        if solidRings then
            shot.SetVar("hot", true)
        end
        pieces[#pieces + 1] = {shot = shot, dx = dx, dy = dy, rim = rim}
    end
    rings[#rings + 1] = {radius = radius, pieces = pieces, delay = lastDelay, twist = twist or 0}
end

local function summon()
    round, clock = round + 1, 0
    solidRings = tier >= 4 or (tier == 3 and round >= 2) or (tier == 2 and round == rounds)
    centerX, centerY = Player.x, Player.y
    -- Pick the roomier horizontal direction. Both exits remain inside the box at corners.
    local inward = centerX > 0 and math.pi or 0
    local slant = (centerY > 0 and -1 or 1) * (centerX > 0 and -1 or 1)
    local opening = inward + slant * 0.46
    if tier == 1 and round == rounds then
        -- Telegraph both exits before ignition, then give the outer ring a later start.
        addRing(54, inward + slant * 0.25)
        addRing(86, inward + slant * 0.85, 0.60)
    elseif tier == 2 and solidRings then
        -- A wider, fixed turn previews the staggered exits on tier three.
        addRing(54, inward + slant * 0.20)
        addRing(88, inward + slant * 0.93, 0.48)
    elseif solidRings then
        -- A clear pocket around the heart, with solid rings from the moment of casting.
        -- Open toward the larger quadrant even when cast against a corner of the arena.
        local reverse = round % 2 == 0
        local inner = reverse and 1.02 or 0.16
        local outer = reverse and 0.16 or 1.02
        local twist = master and 0.20 or (tier == 4 and round >= 3 and 0.10 or 0)
        addRing(master and 46 or 50, inward + slant * inner, 0, slant * twist)
        if master or (tier == 4 and round >= 2) or round >= 3 then
            addRing(master and 80 or 84, inward + slant * outer, master and 0.22 or 0.34, -slant * twist)
        end
        if master and round >= 3 then addRing(114, inward + slant * inner, 0.44, slant * 0.22) end
    else
        addRing(54, opening)
    end
    Encounter.Call("SetAsgoreTrailGesture", "record")
    Audio.PlaySound("Warning", 0.52)
end

function Update()
    if round == 0 then
        clock = clock + Time.dt
        if clock < 0.24 then return end
        summon()
    end
    clock = clock + Time.dt
    local leadTime = tier == 1 and round == rounds and 0.50 or warning
    local age = clock - leadTime
    if age >= 0 and age < Time.dt then
        Encounter.Call("SetAsgoreTrailGesture", "strike")
        Audio.PlaySound("toss", 0.65)
    end
    for i = #rings, 1, -1 do
        local ring = rings[i]
        local contraction = math.max(0, age - ring.delay)
        local radius = ring.radius - speed * contraction
        local turn = ring.twist * math.sin(clock * 2.8)
        local c, s = math.cos(turn), math.sin(turn)
        for _, piece in ipairs(ring.pieces) do
            local shot = piece.shot
            if radius <= 5 then
                shot.Remove()
            elseif age >= 0 then
                if not ring.hot then
                    shot.SetVar("hot", true)
                    shot.sprite.color = piece.rim and white or liveRing
                    shot.sprite.Scale(0.67, 0.67)
                end
            elseif piece.rim then
                local scale = 0.85 + 0.17 * math.sin(clock * 18)
                shot.sprite.Scale(scale, scale)
            end
            if radius > 5 and (solidRings or age >= 0) then
                shot.MoveTo(centerX + radius * (c * piece.dx - s * piece.dy),
                            centerY + radius * (s * piece.dx + c * piece.dy))
            end
        end
        if radius <= 5 then table.remove(rings, i) elseif age >= 0 then ring.hot = true end
    end
    if #rings == 0 and age >= lastDelay + lastRadius / speed + 0.38 then
        if round == rounds then EndWave() else summon() end
    end
end

function OnHit(shot)
    if shot.GetVar("hot") then dealDamage("blast") end
end

function EndingWave()
    Encounter.Call("SetAsgoreTrailGesture", "clear")
end
