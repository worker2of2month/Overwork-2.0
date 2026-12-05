-- The whole barrier fight with an invincible heart: seven phase 3.0 defenses,
-- the absorption, the change into the burning king, five phase 3.5 defenses and
-- the closing white. Checks the 2x king and his poses, the dark eye-flash tells,
-- the SOULs that circle him while their power is used, and the hand-offs.
dofile(UTPRModRoot .. "/Lua/Encounters/Phase 3 - Barrier.lua")
require("Libraries/SoulLessons").skipAll()
local update, tell = Update, BarrierTell
local lastState, age = nil, 0
local waves, flights, colours = {}, 0, {}
local ascendedAt, sawAscendedKing, sawStamp, sawFist, sawGuard, sawDark, done
local lent, circled = {}, 0
function BarrierTell(id, value)
    tell(id, value)
    if ({cyan = 1, orange = 1, purple = 1, green = 1, yellow = 1, blue = 1})[id] then
        colours[#colours + 1] = (phaseThreeAscended and "3.5:" or "3.0:") .. id
    end
end
function Update()
    local state = GetCurrentState()
    if state ~= lastState then
        if state == "DEFENDING" then
            waves[#waves + 1] = nextwaves[1]
            assert(nextwaves[1] == (phaseThreeAscended and "ASGORE_phase3_ascended" or "ASGORE_phase3_barrier"))
        end
        if state == "ACTIONSELECT" and phaseThreeAscended and not ascendedAt then
            ascendedAt = #waves
            assert(ascendedAt == 7, "phase 3.5 must follow the seventh defense, got " .. ascendedAt)
            assert(GetRealGlobal("Overwork.Barrier.Ascended") == true)
            assert(not GetRealGlobal("ow_phase_three_complete"))
        end
        age, lastState = 0, state
    end
    age = age + 1
    local fight = (state == "ACTIONSELECT" or state == "ENEMYSELECT") and age == 2
    local advance = (state == "ENEMYDIALOGUE" or state == "DIALOGRESULT") and age % 6 == 0
    rawset(Input, "Confirm", (fight or advance or state == "ATTACKING" and age == 30) and 1 or 0)
    update()
    local body = barrierScene and barrierScene.stage.king.sprite
    if body and body.isactive then
        assert(body.xscale == 2 and body.yscale == 2, "the barrier king is drawn at 2x")
        local name = body.spritename
        if name:find("ascended/") then sawAscendedKing = true end
        if name:find("groundstrike/stamp") then sawStamp = true end
        if name:find("casting/burn") then sawFist = true end
        if name:find("guard/") then sawGuard = true end
        if body.color[1] < 0.3 then sawDark = true end
        for _, soul in ipairs(barrierScene.stage.souls) do
            if soul.state == "out" and not lent[soul] then flights = flights + 1 end
            lent[soul] = soul.state == "out"
            if soul.state == "orbit" then
                -- The SOUL circles the king's chest, never the player's heart.
                local dx, dy = soul.heart.absx - 324, soul.heart.absy - 340
                assert(math.abs(dx) <= 172 and math.abs(dy) <= 64, "a used SOUL left its orbit round the king")
                circled = circled + 1
            end
        end
    end
    if GetRealGlobal("ow_phase_three_complete") and not done then
        done = true
        assert(#waves == 12, "expected 12 defenses, got " .. #waves)
        assert(GetRealGlobal("Overwork.Barrier.Ascended") == false)
        assert(sawAscendedKing and sawStamp and sawFist and sawGuard, ("king animations missing: ascended %s stamp %s fist %s guard %s"):format(tostring(sawAscendedKing), tostring(sawStamp), tostring(sawFist), tostring(sawGuard)))
        assert(flights >= 20, "SOULs were used only " .. flights .. " times")
        assert(circled > 60 * 20, "SOULs spent too little time circling the king")
        assert(sawDark, "the king never sank into silhouette for a tell")
        local seen = {}
        for _, c in ipairs(colours) do seen[c] = true end
        for _, id in ipairs({"cyan", "orange", "purple", "green", "yellow", "blue"}) do
            assert(seen["3.5:" .. id], "phase 3.5 never lent the " .. id .. " SOUL")
        end
        print(("barrier: 7 + 5 defenses, %d SOUL flights, ascension and white ending completed"):format(flights))
    end
end
