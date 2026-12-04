-- Each score couples a different SOUL discipline to the king's own finishing stroke.
local scores = {
    {"cold_steel", "За спиной Азгора виден свет барьера.", "The barrier glows behind Asgore.",
        {{-40,20},{16,-16},{52,28},{4,0}}},
    {"bellows", "В стекле капсул отражается пламя.", "Flames flicker in the glass of the capsules.",
        {{40,-18},{-12,18},{-60,4},{-12,-28},{36,4}}},
    {"anvil_tracks", "На камне остались три глубокие царапины.", "Three deep scratches mark the stone.",
        {{-36,-26},{8,14},{54,-18},{8,22},{-44,8}}},
    {"honor_guard", "Азгор перехватывает трезубец. Лязг металла разносится по залу.", "Asgore shifts his grip. The ring of metal carries through the hall.",
        {{36,26},{-16,-8},{-66,18},{-16,-20},{36,18}}},
    {"tempered_volley", "От жара воздух дрожит. Свет барьера кажется неровным.", "The air shimmers with heat. The light of the barrier wavers.",
        {{-28,28},{20,-14},{64,20},{18,-16},{-32,20},{4,-14}}},
    {"hammerfall", "Азгор тяжело дышит. В паузах слышен гул барьера.", "Asgore breathes heavily. Between breaths, you hear the barrier hum.",
        {{44,-20},{-4,16},{-52,-16},{-8,20},{40,-18},{0,8}}},
    {"last_oath", "На миг Азгор оглядывается на шесть душ. Затем снова поднимает трезубец.", "Asgore glances back at the six SOULs. Then he raises his trident again.",
        {{-48,20},{0,-18},{48,18},{4,-18},{-46,14},{0,32},{48,0},{4,-26}}}
}

local M = {scores = scores}
local amber, teal = {255,161,53}, {79,225,249}
local function comb(a, horizontal, gap, halfWidth, lead, kind, worldX)
    local limit = horizontal and 72 or 138
    local halfSpan = horizontal and 138 or 72
    for side = -1, 1, 2 do
        for distance = halfWidth + 2, limit + math.abs(gap), 11 do
            local lane = gap + side * distance
            if math.abs(lane) > limit then break end
            local x, y = horizontal and 0 or lane, horizontal and lane or 0
            local function fixToFloor(o)
                o.p.MoveTo(worldX + o.x - Arena.currentx, o.y)
            end
            local o = a.place("px", x, y, lead, 0.21, worldX and fixToFloor or nil, kind)
            if worldX then o.previewMotion = fixToFloor end
            o.p.sprite.Scale(horizontal and 2 * halfSpan or 4, horizontal and 4 or 2 * halfSpan)
            a.paint(o, horizontal and "forge_strip" or "steel_strip", (2*halfSpan)/32, 1, not horizontal)
        end
    end
end

local function moltenOrbit(a)
    local radius, width, lead, lap = 46, 16, 1.25, 3.65
    a.hint("orbit")
    local floor = a.place("px", 0, 0, 0, lead + lap * 2, nil, nil)
    floor.p.sprite.Scale(300,170)
    floor.p.sprite.shader.Set("Asgore","final_forge")
    floor.p.sprite.shader.SetVector("orbitShape",{radius,width,radius,0})
    floor.motion = function(o,t)
        local age = math.max(0, t - lead)
        -- The safe piece reverses on its second lap, at the same place it started.
        local turns = age <= lap and age/lap or 2-age/lap
        local angle = turns * 2 * math.pi
        local dx, dy = math.cos(angle), math.sin(angle)
        o.p.sprite.shader.SetFloat("beat",t)
        o.p.sprite.shader.SetVector("orbitAxis",{dx,dy,0,0})
        o.p.sprite.shader.SetFloat("exposure",t < lead and (0.32 + 0.45*t/lead) or 1)
        if t >= lead then
            o.p.SetVar("danger","fire")
            o.p.SetVar("coolX",dx*radius)
            o.p.SetVar("coolY",dy*radius)
        end
    end
    Audio.PlaySound("bwoar",0.48)
    a.wait(lead + lap)
    Audio.PlaySound("hammerhit",0.40)
    a.wait(lap + 0.05)
end

function M.coda(a, scoreIndex)
    local gates = scores[scoreIndex][4]
    -- Recall also clears the last volley. The long first warning covers an anchored player at either edge.
    a.recall()
    local halfWidth = a.breach and 29 or (scoreIndex >= 5 and 16 or 19)
    local floorCentre = Arena.currentx
    for i, gate in ipairs(gates) do
        local x, y = gate[1], gate[2]
        local lead = i == 1 and 1.65 or (scoreIndex == 7 and 0.57 or 0.65)
        local horizontalFirst = (i + scoreIndex) % 2 == 0
        local interval = 0.13
        local worldX
        if (scoreIndex == 3 or scoreIndex == 6) and i <= 4 then
            worldX = floorCentre
            lead = lead + 0.10
            local shove = require("ArenaPalm")(i % 2 == 1 and 26 or -26, 0, 0.36, 0.51, 0.12)
            local hand = a.place("empty",0,0,0,1.08,function(o)
                if not o.finished then o.finished = shove(Time.dt) end
            end)
            hand.memory = true
        end
        a.hint("gate" .. i)
        comb(a, true, y, halfWidth, lead + (horizontalFirst and 0 or interval), "fire", worldX)
        comb(a, false, x, halfWidth, lead + (horizontalFirst and interval or 0), "trident", worldX)
        Audio.PlaySound("Warning_2", 0.28)
        a.cue("fist", lead)
        a.wait(lead)
        Audio.PlaySound("hammerhit", 0.28)
        a.cue("open", 0.30)
        a.wait(interval + 0.23)

        -- The whole-box flash comes *after* the combs release the player.
        if i % 2 == 0 or i == #gates then
            local still = (math.floor(i / 2) + scoreIndex) % 2 == 0
            local stroke = a.place("px", 0, 0, 0.52, 0.10, nil, "trident")
            stroke.p.sprite.Scale(276, 144)
            stroke.p.sprite.color32 = still and teal or amber
            stroke.p.SetVar("barrierStroke", still and "still" or "move")
            stroke.previewAlpha, stroke.liveAlpha = 0.15, 0.45
            a.hint(still and "still" or "move")
            Audio.PlaySound("eyeflash", 0.45)
            a.wait(0.65)
        end
    end
    if scoreIndex == 7 then moltenOrbit(a) end
end
return M

