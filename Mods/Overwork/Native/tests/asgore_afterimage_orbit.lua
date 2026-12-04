-- This seven-second ellipse used to clear Afterimage on ordinary movement.
dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local update, death = Update, BeforeDeath
local frame, defeated = 0, false

local function orbit()
    frame = frame + 1
    local angle = frame * 2 * math.pi / (7 * 60)
    local dx, dy = 82 * math.cos(angle) - Player.x, 43 * math.sin(angle) - Player.y
    for _, key in ipairs({"Left","Right","Up","Down"}) do rawset(Input, key, 0) end
    if math.abs(dx) > 2 then Input[dx > 0 and "Right" or "Left"] = 2 end
    if math.abs(dy) > 2 then Input[dy > 0 and "Up" or "Down"] = 2 end
end

function BeforeDeath()
    assert(frame > 0 and phaseTwoPattern == "afterimage")
    defeated = true
    print("orbit defeated by Afterimage")
    death()
end

function Update()
    update()
    if defeated then State("DONE"); return end
    local state = GetCurrentState()
    if state == "ACTIONSELECT" then
        assert(frame == 0, "holding the ellipse survived the entire attack")
        assert(Player.hp == 99 and not Player.debugInvincible and not phaseTwoSpell)
        phaseTwoRound, phaseTwoPattern, phaseTwoTarget, phaseTwoRepeat = 7, "afterimage", "king", false
        nextwaves = {"ASGORE_phase2_sixroots"}
        orbit()
        State("DEFENDING")
    elseif state == "DEFENDING" then
        orbit()
    else
        Input.Confirm = Time.frameCount % 8 == 0 and 1 or 0
    end
end
