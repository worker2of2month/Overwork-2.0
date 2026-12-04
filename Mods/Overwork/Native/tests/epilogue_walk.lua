local runtime = getmetatable(_ENV).__index
local function use(direction, flag, value)
    return {direction = direction, flag = "Overwork.Castle" .. flag, value = value}
end

-- Each pair is a target for the player's feet in native map coordinates.
-- Points beyond a doorway keep the direction held until the normal portal fires.
local route = {
    {"throne_ruins", {{316,510},{157,510},{157,507},{154,507},{154,501},{151,501},{151,495},
        {148,495},{148,399},{343,399},{343,402},{352,402},{352,405},{358,405},{358,408},
        {367,408},{367,411},{373,411},{373,414},{496,414},{496,411},{505,411},{505,408},
        {511,408},{511,405},{514,405},{514,399},{517,399},{517,354},{580,354}}},
    {"broken_gallery", {{62,112},{505,112},{505,194},{952,194},{952,158},{1290,158}}},
    {"barrier_overlook", {{132,126},{132,151},{650,151}}},
    {"castle_buttress_walk", {{970,152}}},
    {"castle_upper_landing", {{374,452},{374,247},{251,247},{251,135},{386,135},
        {pushAgainstLanding = true},{650,150}}},
    {"castle_bell_balcony", {{210,162},{210,265},{390,265},use("Down","Bell.Clapper",true),
        {350,265},use("Up","Bell.Strikes",1),use("Up","Bell.Strikes",0),use("Up","Bell.Strikes",1),
        {350,265},{505,265},use("Up","Bell.Strikes",2),{505,265},{350,265},use("Up","Bell.Open",true),
        {350,261},{615,261},{615,153},{874,153}}},
    {"castle_spillway", {{203,162},{203,278},{546,278},{546,155},{794,155}}},
    {"castle_sluice_hall", {{186,156},{186,222},use("Up","Sluice.Level",3),{186,220},{366,220},
        use("Up","Sluice.Level",2),use("Up","Sluice.Level",1),{366,220},{186,220},
        use("Up","Sluice.Level",3),{186,220},{366,220},use("Up","Sluice.Level",2),
        {366,148},{600,148},{600,225},use("Up","Sluice.Open",true),{600,150},{810,150}}},
    {"castle_drain_stair", {{56,390},{173,390},{173,280},{256,280},{256,315},{382,315},
        {382,205},{502,205},{502,129},{650,129}}},
    {"castle_lower_cistern", {{136,160},{136,102},{514,102},{514,138},{646,138}}},
    {"castle_cold_boilerhouse", {{160,138},{160,102},{480,102},{480,10}}},
    {"castle_lift_shaft", {{184,276},{506,276},{506,194},{276,194},{276,100},{644,100}}},
    {"castle_quartermaster_store", {{398,112},{398,70},{408,70},{408,230},{486,230},{486,368}}},
    {"castle_refuge_yard", {{144,102},{330,102},{330,188},{648,188}}},
    {"castle_lower_spillway", {{188,196},{208,196},{208,188},{240,188},{240,178},{282,178},
        {282,164},{324,164},{324,150},{366,150},{366,136},{410,136},{410,132},{646,132}}},
    {"castle_soul_vestibule", {{480,160},{480,-22}}},
    {"castle_counterweight_stair", {{320,324},{500,324},{500,252},{150,252},{150,120},{670,120}}},
    {"castle_infirmary", {{64,112},{550,112},{550,100},{670,100}}},
    {"castle_seal_approach", {{420,180},{420,98},{670,98}}},
    {"castle_barrier_chamber", {{320,104},{320,450},{98,450},{98,654},{208,654},{208,756},
        {420,756},{420,692},{640,692},{640,810},{726,810},{726,1000},{890,1000},{890,1064},
        {1090,1064},{1090,974},{1212,974},{1212,1100},{passage = "Up"},{passage = "Right"},
        {passage = "Up"},{1520,3022},{1520,3244}}}
}

function EventPage0()
    local room = Map.GetName()
    local previous = type(runtime.Input) == "table" and rawget(runtime.Input, "visitedRooms")
    local index = (previous or 0) + 1
    assert(route[index] and route[index][1] == room, "unexpected room at step " .. index .. ": " .. room)
    local player = Event.GetPosition("Player")
    print("ENTER", index, room, player[1], player[2], "CAMERA", Misc.cameraX, Misc.cameraY)
    if index == 1 then
        assert(player[1] == 316 and player[2] == 723, "wrong epilogue spawn")
    elseif room == "broken_gallery" then
        assert(Misc.cameraX == 28 and Misc.cameraY == 30, "gallery camera bounds missing")
    elseif room == "barrier_overlook" then
        assert(Misc.cameraX == 0 and Misc.cameraY == 0, "gallery camera bounds carried into the terrace")
    elseif room == "castle_spillway" then
        assert(GetRealGlobal("Overwork.CastleBell.Open") and Event.GetSprite("WestOutflow").alpha == 0)
        assert(NewAudio.GetAudioName("src", false) == "castle_runnel" and not NewAudio.isStopped("src"))
    elseif room == "castle_sluice_hall" then
        assert(NewAudio.isStopped("src"), "aqueduct ambience followed the player into the dry sluice")
    elseif room == "castle_drain_stair" then
        assert(GetRealGlobal("Overwork.CastleSluice.Open") and GetRealGlobal("Overwork.CastleSluice.Level") == 2)
        assert(NewAudio.GetAudioName("src", false) == "castle_runnel" and not NewAudio.isStopped("src"))
    elseif room == "castle_lower_spillway" then
        assert(Event.GetSprite("Foundation Spillway").shader.isactive and Event.GetSprite("lower_spillway-foundation_arches").shader.isactive)
        assert(NewAudio.GetAudioName("src", false) == "castle_runnel" and not NewAudio.isStopped("src"))
    end
    if index == #route then
        local king = Event.GetPosition("Asgore")
        assert(king[1] == 1520 and king[2] == 3268 and Event.GetDirection("Asgore") == 8)
        assert(Event.GetSprite("Asgore").spritename == "Overworld/Asgore/post_battle/back-1")
    end
    local points, step = route[index][2], 1
    local lastChange, lastFrame = Time.frameCount, -1
    local direction, talk, facingPlayer, heardKing, finished
    local afterUse
    runtime.Input = setmetatable({visitedRooms = index}, {__index = function(_, key)
        if finished then return 0 end
        local frame = Time.frameCount
        if frame ~= lastFrame then
            lastFrame = frame
            local p = Event.GetPosition("Player")
            local target = points[step]
            local advanced
            if target and target.pushAgainstLanding then
                if frame - lastChange >= 36 then
                    assert(p[2] >= 149 and p[2] <= 152, "player entered the vertical face of the stair landing")
                    advanced = true
                end
            elseif target and target.passage then
                advanced = target.passage == "Up" and p[2] > 2900 or target.passage == "Right" and p[2] < 1400
            elseif target and target.flag then
                advanced = GetRealGlobal(target.flag) == target.value
                if advanced then
                    print("Used mechanism", target.flag, target.value)
                    afterUse = p
                end
            elseif target then
                advanced = math.abs(p[1] - target[1]) <= 1.5 and math.abs(p[2] - target[2]) <= 1.5
            end
            if advanced then
                step, lastChange = step + 1, frame
                target = points[step]
            end
            assert(frame - lastChange < 650, room .. " blocked at " .. p[1] .. "," .. p[2] .. " going to waypoint " .. step)
            if afterUse and (p[1] ~= afterUse[1] or p[2] ~= afterUse[2]) then afterUse = nil end
            talk = afterUse ~= nil
            if target and target.pushAgainstLanding then
                direction = "Up"
            elseif target and target.passage then
                direction = target.passage
            elseif target and target.flag then
                direction, talk = target.direction, true
            elseif target then
                if math.abs(p[1] - target[1]) > 1.5 then direction = p[1] < target[1] and "Right" or "Left"
                else direction = p[2] < target[2] and "Up" or "Down" end
            else
                assert(index == #route, "missed doorway in " .. room)
                direction, talk = "Up", true
                local facing = Event.GetDirection("Asgore")
                if facing == 2 and Event.GetSprite("Asgore").spritename == "Overworld/Asgore/post_battle/cloaked" then
                    facingPlayer = true
                end
                local channel = 1
                while not heardKing and NewAudio.Exists("BubbleSound" .. channel) do
                    local voice = "BubbleSound" .. channel
                    heardKing = not NewAudio.isStopped(voice) and NewAudio.GetAudioName(voice, false) == "voices/v_fluffybuns"
                    channel = channel + 1
                end
                if facingPlayer and facing == 8 and Event.GetSprite("Asgore").spritename == "Overworld/Asgore/post_battle/back-1" then
                    assert(heardKing, "Asgore's dialogue voice did not play")
                    assert(NewAudio.GetAudioName("src",false) == "overworld/barrier_hum" and not NewAudio.isStopped("src"))
                    assert(NewAudio.GetVolume("StaticKeptAudio") < 0.06, "score should fall silent by the barrier")
                    print("Completed the epilogue walk and Asgore's conversation", GetLanguage(), frame)
                    finished = true
                    return 0
                end
            end
        end
        if key == "Confirm" then return talk and frame % 24 == 0 and 1 or 0 end
        if key == "Cancel" then return talk and frame % 24 == 12 and 1 or 0 end
        return key == direction and 2 or 0
    end})
end
