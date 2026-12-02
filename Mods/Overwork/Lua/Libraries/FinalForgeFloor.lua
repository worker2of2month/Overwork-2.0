local P = require "TiredPatterns"
local M = {}
local floor, shader, clock

function M.update(t)
    if not floor then
        floor = P.piece("px", 0, 0, nil, "BelowPlayer")
        floor.sprite.Scale(300, 170)
        shader = floor.sprite.shader
        shader.Set("Asgore", "final_forge")
    end
    floor.MoveTo(0, 0)
    clock = t
    shader.SetFloat("beat", t)
end

function M.impact(x, y, strength)
    shader.SetVector("impact", {x, y, clock, strength})
end

function M.gate(x, y, half, strength)
    shader.SetVector("gate", {x, y, half, strength})
end

function M.route(x, side, gap, bend)
    shader.SetVector("route", {x, side, gap, bend})
end

function M.bank(x, y, angle, glow)
    shader.SetVector("bank", {x, y, angle, glow})
end

function M.strike(x, charge, ceilingHeat)
    shader.SetVector("strike", {x, charge, ceilingHeat, 0})
end

function M.shadow(x, y, slope, half)
    shader.SetVector("slabShadow", {x, y, slope, half})
end

function M.orbit(dx, dy, shape)
    shader.SetVector("orbitAxis", {dx, dy, 0, 0})
    shader.SetVector("orbitShape", shape)
end

function M.light(intensity, hot)
    shader.SetFloat("exposure", intensity)
    floor.SetVar("type", hot and "blast" or false)
end

return M
