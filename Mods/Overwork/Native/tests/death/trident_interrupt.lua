dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local start, update = EncounterStarting, Update
local enter, endDefense = EnteringState, DefenseEnding
local visuals, endings, returns = {}, 0, 0
local phase, interrupted = 1, false
local color, speed
revive, deathtext = true, {}

function EncounterStarting()
    start()
    color, speed = Player.sprite.color32, Player.speed
    Input = setmetatable({}, {__index = function(_, key)
        return key == "Confirm" and Time.frameCount % 8 == 0 and 1 or 0
    end})
end

function EnteringState(next, old)
    if enter then enter(next, old) end
    if next == "ACTIONSELECT" and interrupted then
        assert(GetCurrentState() == "DEFENDING" and old == "DEFENDING")
        assert(#Wave == (phase == 1 and 1 or 0))
        returns = returns + 1
    end
end

function DefenseEnding()
    assert(GetCurrentState() == "ACTIONSELECT" and returns == phase)
    endDefense()
    endings = endings + 1
end

function Update()
    update()
    if interrupted and GetCurrentState() == "ACTIONSELECT" then
        assert(endings == phase)
        for _,sprite in ipairs(visuals) do assert(not sprite.isactive, "attack sprite survived") end
        for i=1,3 do assert(Player.sprite.color32[i] == color[i]) end
        assert(Player.speed == speed and asgoreFeet.layer == "BelowArena")
        if phase == 2 then
            print("clean return from interrupted " .. possible_attacks[1])
            State("DONE")
        else
            phase, interrupted, visuals = 2, false, {}
            State("ENEMYDIALOGUE")
        end
    elseif GetCurrentState() == "DEFENDING" and not interrupted then
        local wave = Wave[1]
        if phase == 1 then
            -- Interrupt before the attack's first warning or wind-up exists.
            interrupted = true
            State("ACTIONSELECT")
        else
            Player.hp = Player.maxhp
            if wave.scriptname == "ASGORE_phase1_trident" and wave.warning_sign and wave.warning_sign.isactive then
                visuals = {wave.warning_sign, wave.warning, wave.bullet}
            elseif wave.scriptname == "ASGORE_phase1_tridentswing_2" and wave.eyeflash and wave.eyeflash.isactive then
                visuals = {wave.whiteover, wave.eyeflash}
            elseif wave.scriptname == "ASGORE_phase1_tridentswing" and wave.hands and wave.hands.isactive then
                visuals = {wave.Asgore, wave.hands, wave.trident}
            end
            if #visuals > 0 then
                interrupted = true
                Player.ForceHP(0)
            end
        end
    end
end
