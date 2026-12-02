local P = require "TiredPatterns"
P.arena(224, 152)
local stamps
local tier = P.tier
local delay = ({1.03, 0.82, 0.74, 0.67, 0.60})[tier]
local stampCount = ({2, 3, 3, 4, 5})[tier]
local hotFrames = {P.art .. "prong_glow0", P.art .. "prong_glow1"}
local function stamp(side, lane, reach, vertical)
    local edge = vertical and 76 or 112
    local along = side * (edge - reach / 2)
    local teeth = {}
    for i = -1, 1 do
        local across = lane + i * 35
        local prong = P.piece(P.art .. "prong_warning", vertical and across or along, vertical and along or across)
        prong.sprite.Scale(reach / prong.sprite.width, 1)
        prong.sprite.rotation = vertical and -side * 90 or (side == 1 and 180 or 0)
        prong.ppcollision = true
        teeth[#teeth + 1] = prong
    end
    if vertical then teeth[#teeth + 1] = P.bar(lane, side * (edge-4), 79, 7, P.gold)
    else teeth[#teeth + 1] = P.bar(side * (edge-4), lane, 7, 79, P.gold) end
    teeth.rivets = {}
    for i = -1, 1 do
        local rivet = P.detail(teeth[4], P.fireFrames[1])
        rivet.MoveTo(vertical and i * 35 or 0, vertical and 0 or i * 35)
        rivet.SetAnimation(P.fireFrames, 0.08)
        rivet.Scale(0.53, 0.53)
        rivet.alpha = 0
        teeth.rivets[#teeth.rivets + 1] = rivet
    end
    for _, p in ipairs(teeth) do p.sprite.alpha = 0 end
    return teeth
end
local function begin(round)
    local side = round % 2 == 1 and 1 or -1
    local y = math.max(-34, math.min(34, Player.y))
    local reach = ({145, 170, 179, 185, 190})[tier]
    stamps = {stamp(side, y, reach), stamp(-side, -y, reach)}
    if P.repeatAttack then
        stamps[3] = stamp(-side, math.max(-62, math.min(62, Player.x)), 136, true)
    end
    if tier >= 4 then stamps[4] = stamp(side, -math.max(-62, math.min(62, Player.x)), 140, true) end
    if tier == 5 then stamps[5] = stamp(side, -y, reach) end
    Audio.PlaySound("trident_pickup", 0.65)
end
local function tick(round, t, prev)
    for i, teeth in ipairs(stamps) do
        local offset = (i - 1) * (delay + 0.35)
        local age = t - offset
        if tier >= 3 and stamps[i + 2] and age >= 2 * (delay + 0.35) then
            if not teeth.cooled then
                teeth.cooled = true
                for _, p in ipairs(teeth) do p.SetVar("type", false); p.sprite.alpha = 0 end
                for _, rivet in ipairs(teeth.rivets) do rivet.alpha = 0 end
            end
        elseif age >= 0 then
            local hot = age >= delay
            if hot and prev < offset + delay then
                Audio.PlaySound("hammerhit", 0.7)
                for j, p in ipairs(teeth) do
                    if j <= 3 then p.sprite.SetAnimation(hotFrames, 0.075 + j * 0.013)
                    else p.sprite.color = P.white end
                    p.SetVar("type", "stream")
                end
            end
            local glow = hot and 0.91 + 0.09 * math.cos(age * 19) or 0.46 + 0.48 * P.ease(age / delay)
            for _, p in ipairs(teeth) do p.sprite.alpha = glow end
            for _, rivet in ipairs(teeth.rivets) do
                rivet.alpha = hot and glow or 0.45 * glow
            end
        end
    end
    local age = t - math.min(#stamps - 1, math.floor(t / (delay + 0.35))) * (delay + 0.35)
    local swing = P.ease(age / delay) * (1 - P.ease((age - delay) / 0.32))
    local side = round % 2 == 0 and -1 or 1
    P.pose(side * swing * 11, side * swing * 10, -5 * swing)
end

Update = P.play(3, stampCount * (delay + 0.35) + 0.80, begin, tick)
EndingWave, OnHit = P.clear, P.hit
