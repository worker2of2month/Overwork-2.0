local startWatch, watchUpdate = EncounterStarting, Update
local lastState, stateFrames
local selectedSecond = false
local checkedMiss = false
local falls = {}

function EncounterStarting()
    if startWatch then startWatch() end
    for _, guard in ipairs(enemies) do
        local fullHP, handle = guard.hp, guard.HandleAttack
        guard.HandleAttack = function(damage)
            if damage == -1 then
                assert(guard.hp == fullHP, "a missed swing damaged a guard")
                checkedMiss = true
            else
                assert(damage == 99 and guard.hp == fullHP - 99, "a landed swing must deal exactly 99 damage")
                print("Castle watch hit for 99", guard.name)
                falls[guard] = {seen = {}, poses = 0}
            end
            if handle then handle(damage) end
        end
    end
end

function Update()
    if watchUpdate then watchUpdate() end
    for guard, fall in pairs(falls) do
        if guard.isactive then
            local sprite = guard.monstersprite
            local pose = sprite.spritename
            if sprite.alpha > 0 and pose:match("%-fall%d+$") and not fall.seen[pose] then
                fall.seen[pose] = true
                fall.poses = fall.poses + 1
            end
        else
            assert(fall.poses >= 6, "guard vanished before playing its full fall: " .. guard.name)
            print("Played full castle watch fall", guard.name)
            falls[guard] = nil
        end
    end
    local state = GetCurrentState()
    if state ~= lastState then lastState, stateFrames = state, 0 end
    stateFrames = stateFrames + 1
    if state == "DEFENDING" and GetLanguage() == "en" and not GetAlMightyGlobal("WalkTest.WatchLoss") then
        assert(not GetRealGlobal("Overwork.CastleWatch.Defeated"))
        SetAlMightyGlobal("WalkTest.WatchLoss", true)
        deathtext = {}
        Player.Hurt(9999)
        return
    end
    local confirm, cancel, down = false, false, false
    if state == "ACTIONSELECT" then
        assert(NewAudio.GetAudioName("src", false) == "anticipation_post_genocide" and Audio.isPlaying,
               "wrong castle guard battle music")
        if stateFrames == 2 then
            for _, name in ipairs({"FIGHT", "ACT", "ITEM", "MERCY"}) do
                local button = UI[name:lower() .. "btn"]
                local frame = UI.GetCurrentButton() == name and "_1" or "_0"
                assert(button.alpha == 1 and button.spritename == "UI/LastStand/" .. name:lower() .. frame, name)
            end
            assert(UI.hpbar.background.spritename == "UI/LastStand/hp_empty")
            assert(UI.hpbar.fill.spritename == "UI/LastStand/hp_full")
        end
        confirm = stateFrames == 2
    elseif state == "ENEMYSELECT" then
        -- Start with the other guard on the second language run.
        down = GetLanguage() == "ru" and not selectedSecond and stateFrames == 2
        if down then selectedSecond = true end
        confirm = stateFrames == 4
    elseif state == "ATTACKING" then
        if GetLanguage() == "ru" then
            confirm = checkedMiss and stateFrames == 16
        else
            confirm = stateFrames == 36
        end
    elseif state ~= "DEFENDING" then
        confirm = stateFrames % 8 == 3
        cancel = stateFrames % 8 == 6
    end
    rawset(Input, "Confirm", confirm and 1 or 0)
    rawset(Input, "Cancel", cancel and 1 or 0)
    rawset(Input, "Down", down and 1 or 0)
end
