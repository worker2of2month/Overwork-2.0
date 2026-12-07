-- A single fire jet from a nozzle on the box wall, drawn like the king's brand
-- (Waves/ASGORE_phase1_brand.lua): a pilot flame grows in the mouth during the
-- warning, then the full jet crosses the box and burns before it cools.
-- Each wave owns its jets and passes its hits through jets.hit.
local damage = require "AsgoreDamage"
local art = "asgore_phase1/attack/forge/"
local ignition = {art .. "jet_ignite0", art .. "jet_ignite1", art .. "jet_ignite2"}
local flames = {}
for i = 0, 5 do flames[i + 1] = art .. "jet" .. i end
-- The brand's jet height: a soul fits beside a fully lit stream on a 35 px pitch.
local thickness = 0.84

local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

local function frameAt(age, burn, index)
    local edge = math.min(age, burn - age)
    if edge < 0.15 then return ignition[math.min(3, 1 + math.floor(edge / 0.05))] end
    return flames[1 + (math.floor((age - 0.15) / 0.07) + 2 * index) % #flames]
end

return function()
    local forge, jets = {}, {}
    local showLane = require("Telegraphs").detailed

    -- x, y: the nozzle on the wall. angle: the way the jet points, in degrees.
    -- length: how far it reaches. warning and burn are in seconds. A bare jet
    -- has no nozzle: it vents from something already in the box. width scales
    -- the brand's jet (21 px across); a thin jet hugs a narrow lane.
    function forge.fire(x, y, angle, length, warning, burn, bare, width)
        local function piece(image)
            local p = CreateProjectile(art .. image, x, y, "ArenaClipped")
            p.SetVar("forgeJet", true)
            p.sprite.SetPivot(0, 0.5)
            p.sprite.rotation = angle
            return p
        end
        local jet = {age = -warning, warning = warning, burn = burn, scale = (length + 18) / 160,
                     index = #jets + 1, thickness = thickness * (width or 1)}
        if showLane then
            jet.guide = piece("jet_guide")
            jet.guide.sprite.Scale(length / 160, 1)
        end
        jet.p = piece("jet_ignite0")
        jet.p.ppcollision = true
        jet.p.sprite.alpha = 0
        if not bare then jet.nozzle = piece("jet_nozzle") end
        jets[#jets + 1] = jet
        Audio.PlaySound("trident_pickup", 0.4)
    end

    function forge.update()
        for i = #jets, 1, -1 do
            local jet = jets[i]
            jet.age = jet.age + Time.dt
            if jet.age < 0 then
                local heat = ease(1 + jet.age / jet.warning)
                if jet.guide then jet.guide.sprite.alpha = 0.42 + heat * 0.52 end
                if jet.nozzle then jet.nozzle.sprite.alpha = 0.55 + 0.45 * ease((jet.age + jet.warning) / 0.14) end
                -- A pilot flame catches inside the mouth before the full jet launches.
                jet.p.sprite.alpha = heat
                jet.p.sprite.Scale(jet.scale * (0.28 + 0.72 * heat), jet.thickness * (0.55 + 0.45 * heat))
            elseif jet.age < jet.burn then
                if not jet.lit then
                    jet.lit = true
                    if jet.guide then jet.guide.sprite.alpha = 0 end
                    jet.p.sprite.Scale(jet.scale, jet.thickness)
                    jet.p.sprite.alpha = 1
                    jet.p.SetVar("type", "stream")
                    Audio.PlaySound("bwoar", 0.56)
                end
                local frame = frameAt(jet.age, jet.burn, jet.index)
                if frame ~= jet.frame then
                    jet.p.sprite.Set(frame)
                    jet.frame = frame
                end
            else
                local cooled = ease((jet.age - jet.burn) / 0.18)
                if jet.p.isactive then jet.p.Remove() end
                if jet.guide and jet.guide.isactive then jet.guide.Remove() end
                if jet.nozzle then jet.nozzle.sprite.alpha = 1 - cooled end
                if cooled >= 1 then
                    if jet.nozzle then jet.nozzle.Remove() end
                    table.remove(jets, i)
                end
            end
        end
    end

    function forge.hit(p)
        if not p.GetVar("forgeJet") then return false end
        if p.GetVar("type") == "stream" then damage("stream") end
        return true
    end

    function forge.clear()
        for _, jet in ipairs(jets) do
            for _, p in ipairs({jet.p, jet.guide, jet.nozzle}) do
                if p and p.isactive then p.Remove() end
            end
        end
        jets = {}
    end

    return forge
end
