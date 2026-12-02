local effects = require "TridentEffects"

-- Waves run in a separate Lua environment. Use the rig owned by the encounter.
function HideAsgore()
    Encounter.Call("HideAsgore")
end

local attackFolder = "asgore_phase1/attack/"
local silhouette

-- Keep projectile coordinates and collisions exactly as in the original wave.
function CreateAsgoreSilhouette(centerX, centerY)
    local mask = CreateProjectileAbs("asgore_phase1/attack/tridentswing", 320, 360, "BelowArena")
    mask.sprite.Scale(0.34, 0.34)
    mask.sprite.alpha = 0

    silhouette = effects.create(attackFolder .. "silhouette", "BelowArena")
    silhouette.Scale(2, 2)
    silhouette.SetParent(mask.sprite)
    silhouette.SetAnchor(0.5, 0.5)
    if centerX then
        silhouette.MoveToAbs(centerX, centerY)
    else
        silhouette.MoveTo(0, 7)
    end
    return mask
end

function RemoveAsgoreSilhouette()
    if silhouette and silhouette.isactive then
        silhouette.Remove()
    end
    silhouette = nil
end

-- The left double faces inward; its weapon must still telegraph the world-space direction.
local function spriteDirection(direction, xscale)
    if xscale < 0 then return direction == "left" and "right" or "left" end
    return direction
end

function CreateAsgoreHold(direction, color, x, y, mirror)
    local xscale = mirror and -2 or 2
    local facing = spriteDirection(direction, xscale)
    local function layer(name)
        local sprite = effects.create(attackFolder .. name .. facing, "BelowArena")
        sprite.Scale(xscale, 2)
        sprite.SetPivot(0.5, 0)
        sprite.MoveTo(x, y)
        return sprite
    end

    local body = layer("hold_")
    local weapon = layer("weapon_")
    -- Slide the shaft along its own axis so the raised stance still shows all three tips.
    weapon.Move(direction == "left" and 18 or -18, -32)
    weapon.color = color
    return body, weapon, layer("hands_")
end

local function rippleLayer(sprite, bodyY, phase, amplitude)
    local shader = sprite.shader
    if not shader.isactive then
        shader.Set("Asgore", "split_wave")
        shader.SetTexture("spritePixels", sprite.spritename)
    end
    shader.SetFloat("phase", phase)
    shader.SetFloat("amplitude", amplitude)
    shader.SetFloat("rowOffset", (bodyY - sprite.absy) / sprite.yscale)
end

function RippleAsgore(body, weapon, hands, phase, amplitude)
    rippleLayer(body, body.absy, phase, amplitude)
    rippleLayer(weapon, body.absy, phase, amplitude)
    rippleLayer(hands, body.absy, phase, amplitude)
end

-- In both wind-up frames the feet stay planted. Each frame draws the grip
-- two native pixels farther back and one up; the haft follows both palms.
function WindUpAsgore(body, weapon, hands, direction, pose)
    body.Set(attackFolder .. pose .. "_" .. spriteDirection(direction, body.xscale))
    if body.shader.isactive then body.shader.SetTexture("spritePixels", body.spritename) end
    local dx = (direction == "left" and -2 or 2) * math.abs(body.xscale)
    local dy = body.yscale
    weapon.Move(dx, dy)
    hands.Move(dx, dy)
end

function StrikeAsgore(body, direction, frameTime, twin)
    if body.shader.isactive then body.shader.Revert() end
    local facing = spriteDirection(direction, body.xscale)
    local swing = attackFolder .. "swing"
    local followThrough = attackFolder .. "swing_" .. facing
    local hold = attackFolder .. "hold_" .. facing
    if twin then
        body.SetAnimation({swing, followThrough, hold, "empty"}, frameTime)
    else
        body.SetAnimation({swing, swing, followThrough, followThrough, hold, "empty"}, frameTime)
    end
end
