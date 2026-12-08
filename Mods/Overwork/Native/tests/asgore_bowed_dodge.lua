dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local start, update, beginDialogue = EncounterStarting, Update, EnemyDialogueStarting
local create = CreateSprite
local bowed = "asgore_phase1/ending/bowed"
local heads, spread, misses = {}, false, 0
local meterFrames = 0
local createText, label, guarded = CreateText, nil, false
local ru = GetLanguage() == "ru"
local blockedLabel = ru and "БЛОК" or "BLOCKED"
local missLabel = ru and "МИМО" or "MISS"
local function joint(sprite, x, y)
    local angle = math.rad(sprite.rotation)
    return sprite.absx + x * math.cos(angle) - y * math.sin(angle),
           sprite.absy + x * math.sin(angle) + y * math.cos(angle)
end
local function checkJoint(a, b, x, y)
    local ax, ay = joint(a, x, y)
    local bx, by = joint(b, x, y)
    assert((ax - bx)^2 + (ay - by)^2 < 2, "arm joint separated during block")
end
function CreateText(text, ...)
    if type(text) == "string" and text:find("[font:uidamagetext]", 1, true) then
        label = text:match("([^%]]+)$")
        if label == blockedLabel then
            assert(math.abs(asgoreSpear.rotation - 31.36) < 0.1, "impact before the shaft was level")
            local enemy = enemies[1]
            local body = enemy.monstersprite
            local tipX = body.absx + enemy.GetVar("__utprSliceX") - 2
            local tipY = body.absy + body.height / 2 + enemy.GetVar("__utprSliceY") - 10
            local shaftX, shaftY = joint(asgoreSpear, 10, 21)
            assert(math.abs(tipX - shaftX) <= 6 and math.abs(tipY - shaftY) <= 5,
                   "the strike missed the shaft between the hands")
            assert(meterFrames - 36 < 24, "block feedback lagged behind the swing")
        end
    end
    return createText(text, ...)
end

function CreateSprite(name, layer, ...)
    local sprite = create(name, layer, ...)
    if layer == "AsgoreMiss" and name == bowed then heads[#heads + 1] = sprite end
    return sprite
end

function EncounterStarting()
    start()
    enemies[1].landedHits = 20
    enemies[1].exhausted = true
end

function Update()
    update()
    local state = GetCurrentState()
    rawset(Input, "Confirm", 0)
    -- The opening is covered by asgore_music and asgore_buttons.
    rawset(Input, "Menu", state == "ASGOREINTRO" and 1 or 0)
    if state == "ACTIONSELECT" and asgoreHead.spritename == bowed then
        enemies[1].def = 0  -- A confirmed strike would otherwise damage Asgore.
        State("ATTACKING")
    elseif state == "ATTACKING" then
        -- Let the first meter expire, then confirm the next swing.
        if misses == 1 then
            meterFrames = meterFrames + 1
            if meterFrames == 36 then rawset(Input, "Confirm", 1) end
        end
        if misses == 1 and asgoreSpear.rotation ~= 0 then
            assert(asgoreHead.alpha == 1 and asgoreSpear.alpha == 1)
            checkJoint(asgoreLeftUpperArm, asgoreLeftForearm, -11, 13)
            checkJoint(asgoreRightUpperArm, asgoreRightForearm, 131, -13)
            checkJoint(asgoreLeftForearm, asgoreSpear, -31, 31)
            checkJoint(asgoreRightForearm, asgoreSpear, 115, -35)
            if math.abs(asgoreSpear.rotation - 31.36) < 0.1 then guarded = true end
        end
        if #heads == 2 and heads[1].isactive and heads[1].absx < asgoreHead.absx - 2
                and heads[2].absx > asgoreHead.absx + 2 then
            assert(asgoreHead.alpha == 0)
            spread = true
        end
    end
end

function EnemyDialogueStarting()
    beginDialogue()
    if misses == 0 then
        assert(label == missLabel and spread and not guarded)
        assert(not heads[1].isactive and not heads[2].isactive)
    else
        assert(label == blockedLabel and guarded, "confirmed swing did not meet the trident")
        assert(#heads == 0 and asgoreSpear.rotation == 0 and enemies[1].hp == 1000)
    end
    assert(asgoreHead.alpha == 1 and asgoreHead.spritename == bowed)
    assert(enemies[1].landedHits == 20 + misses)
    heads, spread, misses = {}, false, misses + 1
    if misses == 2 then
        print("bowed timeout dodge and trident block verified")
        State("DONE")
    else
        State("ACTIONSELECT")
    end
end
