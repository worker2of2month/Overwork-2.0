local P = require "TiredPatterns"
P.arena(224, 152)

local tier = P.tier
local showLane = (Encounter.campaignDifficulty or 3) <= 2
local windup = ({1.03, 0.82, 0.74, 0.67, 0.60})[tier]
local volleyCount = ({2, 3, 4, 4, 5})[tier]
local burn = ({0.68, 0.75, 0.82, 0.88, 0.92})[tier]
local spacing = 35
local jetHeight = 0.84 -- Leave room for the soul between two fully lit streams.
local returnBeat = burn + ({0.42, 0.38, 0.32, 0.28, 0.25})[tier]
local crossBeat = ({1.35, 1.18, 1.05, 0.84, 0.76})[tier]
local ignition = {P.art.."jet_ignite0", P.art.."jet_ignite1", P.art.."jet_ignite2"}
local flames = {}
for i = 0, 5 do flames[i+1] = P.art.."jet"..i end
local volleys

local function mount(image, side, vertical, across, depth)
    local along = side * ((vertical and 76 or 112) - depth)
    local p = P.piece(P.art..image, vertical and across or along, vertical and along or across)
    p.sprite.SetPivot(0, 0.5)
    p.sprite.rotation = vertical and -side*90 or (side == 1 and 180 or 0)
    return p
end

local function aim(volley)
    if volley.replyTo then
        -- The return bank fires halfway between the first bank's interior jets.
        volley.side = -volley.replyTo.side
        volley.lane = volley.replyTo.lane
        return
    end
    local along = volley.vertical and Player.y or Player.x
    local across = volley.vertical and Player.x or Player.y
    if math.abs(along) > 5 then volley.side = along > 0 and 1 or -1 end
    local limit = (volley.vertical and 112 or 76) - spacing - 7
    -- Shifting by a whole pitch preserves the aimed lane near the rim.
    if across > limit then across = across-spacing
    elseif across < -limit then across = across+spacing end
    volley.lane = math.max(-limit, math.min(limit, across))
end

local function openPorts(volley)
    aim(volley)
    volley.ports = {}
    local depth = volley.vertical and 76 or 112
    local rim = (volley.vertical and 112 or 76) - 6
    -- Extend the solid body of the flame to the opposite wall, beyond its taper.
    volley.scale = (2 * depth + 18) / 160
    local function addPort(lane)
        local function piece(image, depth) return mount(image, volley.side, volley.vertical, lane, depth) end
        local guide
        if showLane then
            guide = piece("jet_guide", 0)
            guide.sprite.Scale(2 * depth / 160, 1)
        end
        local jet = piece("jet_ignite0", 0)
        jet.sprite.Scale(volley.scale, jetHeight)
        jet.ppcollision = true
        jet.sprite.alpha = 0
        local nozzle = piece("jet_nozzle", 0)
        volley.ports[#volley.ports + 1] = {guide = guide, jet = jet, nozzle = nozzle}
    end
    -- Anchor a nozzle at each wall. Fill the space between them on the aimed
    -- pitch, merging near-coincident ports into the rim nozzle.
    local origin = volley.lane + (volley.replyTo and spacing / 2 or 0)
    addPort(-rim)
    for k = math.ceil((-rim + 8 - origin) / spacing), math.floor((rim - 8 - origin) / spacing) do
        addPort(origin + k * spacing)
    end
    addPort(rim)
    Audio.PlaySound("trident_pickup", 0.4)
end

local function begin(round)
    volleys = {}
    local vertical = round % 2 == 0
    local at = 0
    for i = 1, volleyCount, 2 do
        local lead = {at=at, side=round % 2 == 1 and 1 or -1, vertical=vertical}
        volleys[i] = lead
        if i < volleyCount then
            volleys[i+1] = {at=at+returnBeat, vertical=vertical, replyTo=lead}
        end
        vertical = not vertical
        at = at + returnBeat + crossBeat
    end
end

local function jetFrame(age, index)
    local edge = math.min(age, burn-age)
    if edge < 0.15 then return ignition[math.min(3, 1 + math.floor(edge / 0.05))] end
    return flames[1 + (math.floor((age-0.15)/0.07) + 2*index) % #flames]
end

local function updateVolley(volley, age)
    if volley.finished or age < 0 then return end
    if not volley.ports then openPorts(volley) end
    local fired = age - windup
    if fired >= burn then
        local cooled = P.ease((fired-burn)/0.18)
        for _, port in ipairs(volley.ports) do
            if port.jet.isactive then
                port.jet.Remove()
                if port.guide then port.guide.Remove() end
            end
            port.nozzle.sprite.alpha = 1-cooled
            if cooled >= 1 then port.nozzle.Remove() end
        end
        volley.finished = cooled >= 1
        return
    end
    local lighting = fired >= 0 and not volley.firing
    if lighting then
        Audio.PlaySound("bwoar", 0.56)
        volley.firing = true
    end
    for i, port in ipairs(volley.ports) do
        if volley.firing then
            local frame = jetFrame(fired, i)
            if frame ~= port.frame then
                port.jet.sprite.Set(frame)
                port.frame = frame
            end
            if lighting then
                if port.guide then port.guide.sprite.alpha = 0 end
                port.jet.sprite.Scale(volley.scale, jetHeight)
                port.jet.sprite.alpha = 1
                port.jet.SetVar("type", "stream")
            end
        else
            local heat = P.ease(age/windup)
            if port.guide then port.guide.sprite.alpha = 0.42 + heat*0.52 end
            port.nozzle.sprite.alpha = 0.55 + 0.45*P.ease(age/0.14)
            -- A pilot flame catches inside the mouth before the full jet launches.
            port.jet.sprite.alpha = heat
            port.jet.sprite.Scale(volley.scale * (0.28 + 0.72*heat), jetHeight * (0.55 + 0.45*heat))
        end
    end
end

local function tick(round, t)
    local cue = volleys[1]
    for _, volley in ipairs(volleys) do
        if t < volley.at then break end
        updateVolley(volley, t-volley.at)
        cue = volley
    end
    local age = t - cue.at
    local swing = P.ease(age/windup) * (1-P.ease((age-windup)/0.32))
    P.pose(cue.side*swing*11, cue.side*swing*10, -5*swing)
end

local lastCue = math.floor(volleyCount/2)*returnBeat + math.floor((volleyCount-1)/2)*crossBeat
Update = P.play(3, lastCue + windup + burn + 0.36, begin, tick)
EndingWave, OnHit = P.clear, P.hit
