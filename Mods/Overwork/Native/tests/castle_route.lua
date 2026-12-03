local runtime = getmetatable(_ENV).__index

local function driveChest()
    local restored = GetRealGlobal("ChestTest.Prepared")
    local ready = false
    local choice, open = General.SetChoice, Inventory.SpawnBoxMenu
    General.SetChoice = function(options, ...)
        assert(options[1] == (GetLanguage() == "ru" and "Открыть" or "Open"))
        return choice(options, ...)
    end
    Inventory.SpawnBoxMenu = function()
        assert(Inventory.GetItemCount() == 8, "castle bag should be full before exchanging items")
        local keys
        if restored then
            assert(Player.GetWeapon() == "Burnt Pan" and Player.GetArmor() == "Cloudy Glasses")
            -- Deposit a Snowman Piece and retrieve the pie previously stored in this box.
            keys = {"Confirm", "Right", "Down", "Down", "Down", "Confirm", "Cancel"}
        else
            -- Deposit the first three foods, then withdraw a pan, glasses and a Snowman Piece.
            keys = {"Confirm", "Confirm", "Confirm", "Right", "Down", "Confirm", "Confirm", "Down", "Confirm", "Cancel"}
        end
        local route, start = runtime.Input, Time.frameCount
        runtime.Input = setmetatable({}, {__index = function(_, key)
            return keys[Time.frameCount - start] == key and 1 or 0
        end})
        open()
        runtime.Input = route
        if restored then
            assert(Inventory.GetItemID("Butterscotch Pie") == 8, "box contents changed on reload")
            if GetAlMightyGlobal("ChestTest.EmptyNextVisit") then
                while Inventory.GetItemCount() > 0 do Inventory.RemoveItem(1) end
            end
            ready = true
        else
            assert(Inventory.GetItemID("Burnt Pan") == 6 and Inventory.GetItemID("Cloudy Glasses") == 7)
            Player.SetWeapon("Burnt Pan")
            Player.SetArmor("Cloudy Glasses")
            assert(Inventory.GetItemCount() == 8 and Inventory.GetItemID("Stick") == 7 and Inventory.GetItemID("Bandage") == 8)
            SetRealGlobal("ChestTest.Prepared", true)
            General.Save(true)
            print("saved chest contents, prepared bag and equipment")
            General.TitleScreen()
        end
    end
    local chest = Event.GetPosition("CastleChest")
    assert(chest[1] > 120 and chest[1] < 480, "expected the chest between the entrance and the first pillar")
    runtime.Input = setmetatable({}, {__index = function(_, key)
        local x = Event.GetPosition("Player")[1]
        if key == "Confirm" then return not ready and x >= chest[1] - 1 and Time.frameCount % 8 == 0 and 1 or 0 end
        local target = ready and 2279 or chest[1] - 1
        return key == (x < target and "Right" or "Up") and 2 or 0
    end})
end

local function heardKing()
    local i = 1
    while NewAudio.Exists("BubbleSound" .. i) do
        local channel = "BubbleSound" .. i
        if not NewAudio.isStopped(channel) and NewAudio.GetAudioName(channel, false) == "voices/v_fluffybuns" then
            return true
        end
        i = i + 1
    end
    return false
end

function EventPage0()
    local hall = Map.GetName() == "throne_room"
    local russian = GetLanguage() == "ru"
    assert(NewAudio.GetAudioName("StaticKeptAudio", false) == "smallshock", "wrong castle music")
    local player = Event.GetSprite("Player")
    assert(player.spritename:match("^FriskUT/"), "Frisk should enter both maps")
    local entrance, entryFrame, cameraStart = Event.GetPosition("Player"), Time.frameCount, Misc.cameraY
    local speeches, flashFrames, sampledFrame = 0, 0, -1
    local sawPan, heardVoice, glancedAway, finalRead, atWindow
    if hall then
        assert(NewAudio.GetPlayTime("StaticKeptAudio") > 1, "music restarted at the door")
        assert(Event.GetSprite("Asgore").spritename == "Overworld/Asgore/cloaked")
        local dialog, fight = General.SetDialog, General.SetBattle
        General.SetDialog = function(pages, ...)
            speeches = speeches + 1
            for _, line in ipairs(pages) do
                assert(line:find("[voice:v_fluffybuns]", 1, true))
                local sample = CreateText("[font:uidialog][instant]" .. line, {0, 0}, 552)
                assert(sample.GetTextWidth() <= 552 and sample.GetTextHeight() <= 130, line)
                sample.Remove()
            end
            local king = Event.GetPosition("Asgore")
            if speeches == 1 then
                assert(sawPan and Time.frameCount - entryFrame > 100)
                assert(king[2] - Misc.cameraY > 190 and king[2] - Misc.cameraY < 310)
            elseif speeches == 2 then
                assert(king[1] < 160 and Event.GetDirection("Asgore") == 4, "Asgore must face the unseen left window")
                atWindow = true
            elseif speeches == 3 then
                assert(king[1] == entrance[1] and king[2] - entrance[2] >= 140 and king[2] - entrance[2] <= 180)
            elseif speeches == 4 then
                assert(glancedAway and Event.GetDirection("Asgore") == 2)
                local text = table.concat(pages, " ")
                local cues = russian and {"пророчество", "истребление", "Сноуден", "Тори"}
                    or {"prophecy", "extermination", "Snowdin", "Tori"}
                local start = 1
                for _, cue in ipairs(cues) do
                    local _, last = text:find(cue, start, true)
                    assert(last, cue)
                    start = last + 1
                end
            elseif speeches == 5 then
                assert(pages[#pages]:find(russian and "пройти дальше" or "go any further", 1, true))
                assert(Event.GetSprite("Asgore").spritename == "Overworld/Asgore/cloaked-stern")
            end
            dialog(pages, ...)
            atWindow = false
            if speeches == 5 then finalRead = true end
        end
        General.SetChoice = function() error("the soul transition should follow the final line directly") end
        General.SetBattle = function(name, mode, noFlee)
            assert(finalRead and heardVoice and speeches == 5)
            assert(flashFrames >= 4 and flashFrames <= 9, "expected a brief Chara flash")
            assert(player.spritename == "FriskUT/13" and mode == "fast" and noFlee)
            assert(name == "Encounter Asgore")
            print("verified castle audience and battle")
            return fight(name, mode, noFlee)
        end
    else
        driveChest()
        return
    end
    runtime.Input = setmetatable({}, {__index = function(_, key)
        if key == "Confirm" and sampledFrame ~= Time.frameCount then
            sampledFrame = Time.frameCount
            local pos = Event.GetPosition("Player")
            assert(pos[1] == entrance[1] and pos[2] == entrance[2], "movement unlocked during the audience")
            if atWindow then
                assert(not Event.IsMoving("Asgore") and Event.GetDirection("Asgore") == 4)
                assert(Event.GetSprite("Asgore").spritename == "Overworld/Asgore/left-1")
            end
            if player.spritename:match("^CharaOW/") then
                assert(finalRead, "Chara appeared before the last line finished")
                flashFrames = flashFrames + 1
            else
                assert(player.spritename:match("^FriskUT/"))
            end
            if Misc.cameraY > cameraStart + 10 and Misc.cameraY < cameraStart + 190 then sawPan = true end
            if speeches == 3 and Event.GetDirection("Asgore") == 4 then glancedAway = true end
            if speeches > 0 and not heardVoice then heardVoice = heardKing() end
        end
        if key == "Confirm" then return speeches > 0 and Time.frameCount % 8 == 0 and 1 or 0 end
        return key == "Up" and 2 or 0
    end})
end
