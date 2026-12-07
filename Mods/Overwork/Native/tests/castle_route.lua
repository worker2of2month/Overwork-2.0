local runtime = getmetatable(_ENV).__index

local function driveChest()
    local restored = GetRealGlobal("ChestTest.Prepared")
    local ready = false
    local choice, open = General.SetChoice, Inventory.SpawnBoxMenu
    General.SetChoice = function(options, ...)
        assert(options[1] == (GetLanguage() == "ru" and "Открыть" or "Open"))
        if not restored and GetLanguage() == "ru" then
            -- Exercise a previously stocked chest on one of the two language runs.
            for _, name in ipairs({"Torn Notebook", "Burnt Pan", "Cloudy Glasses", "Stained Apron", "Snowman Piece", "Legendary Hero"}) do
                assert(Inventory.AddItemToBox(name))
            end
            SetRealGlobal("Overwork.CastleChest.Stocked", 6)
        end
        return choice(options, ...)
    end
    Inventory.SpawnBoxMenu = function()
        assert(Inventory.GetItemCount() == 8, "castle bag should be full before exchanging items")
        local keys
        if restored then
            assert(Player.GetWeapon() == "Real Knife" and Player.GetArmor() == "Cloudy Glasses")
            -- Deposit a Snowman Piece and retrieve the pie previously stored in this box.
            keys = {"Confirm", "Right", "Down", "Down", "Confirm", "Cancel"}
        else
            -- Deposit the first three foods, then withdraw glasses, a Snowman Piece and Nice Cream.
            assert(Player.GetWeapon() == "Real Knife" and Player.GetWeaponATK() == 99)
            assert(Player.GetArmor() == "The Locket" and Player.GetArmorDEF() == 99)
            keys = {"Confirm", "Confirm", "Confirm", "Right", "Confirm", "Down", "Confirm", "Down", "Confirm", "Cancel"}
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
            assert(Inventory.GetItemID("Cloudy Glasses") == 6 and Inventory.GetItemID("Nice Cream") == 8)
            Player.SetArmor("Cloudy Glasses")
            assert(Inventory.GetItemCount() == 8 and Inventory.GetItemID("The Locket") == 8)
            SetRealGlobal("ChestTest.Prepared", true)
            General.Save(true)
            print("saved chest contents, prepared bag and equipment")
            General.TitleScreen()
        end
    end
    local chest = Event.GetPosition("CastleChest")
    local star = Event.GetPosition("Save")
    assert(star[1] == 40 and chest[1] == 140 and star[2] == 80 and chest[2] == 80)
    runtime.Input = setmetatable({}, {__index = function(_, key)
        local x = Event.GetPosition("Player")[1]
        if key == "Confirm" then return not ready and x >= chest[1] - 1 and Time.frameCount % 8 == 0 and 1 or 0 end
        local target = ready and 2279 or chest[1] - 1
        local direction = x < target and "Right" or (ready and "Up" or "Down")
        return key == direction and 2 or 0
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
    local map = Map.GetName()
    local russian = GetLanguage() == "ru"
    assert(NewAudio.GetAudioName("StaticKeptAudio", false) == "smallshock", "wrong castle music")
    local player = Event.GetSprite("Player")
    assert(player.spritename:match("^FriskUT/"), "Frisk should enter every castle map")
    local entrance, entryFrame, cameraStart = Event.GetPosition("Player"), Time.frameCount, Misc.cameraY
    local speeches, flashFrames, sampledFrame = 0, 0, -1
    local expressions = {}
    local sawPan, heardVoice, glancedAway, finalRead, atWindow, approachStarted
    local deaths = audienceDeaths or 0
    local fourthReturn = deaths == 4
    local previousChildY, previousKingY, movingFrames = nil, nil, 0
    local returning = deaths > 0
    local approachSpeech = returning and 1 or 5
    if map == "castle_crypt" then
        assert(entrance[1] == 120 and entrance[2] == 160)
        local redX = Event.GetPosition("RedCoffin")[1]
        assert(redX - entrance[1] >= 70, "the coffin row must clear the entrance")
        local coffins = {"Red", "Orange", "Yellow", "Green", "Cyan", "Blue", "Purple"}
        local previousX, rowY
        for _, color in ipairs(coffins) do
            local pos = Event.GetPosition(color .. "Coffin")
            assert(not previousX or (pos[1] > previousX and pos[2] == rowY), "coffin row out of order")
            previousX, rowY = pos[1], pos[2]
        end
        local inspected = 0
        local show = General.SetDialog
        General.SetDialog = function(pages, formatted)
            local label
            assert(formatted, "inspection descriptions should use the native asterisk prefix")
            if inspected == 0 then label = russian and "Красное сердце" or "red heart"
            else label = russian and "холодному камню" or "cold stone" end
            assert(pages[1]:find(label, 1, true))
            assert(Event.GetName() == coffins[inspected + 1] .. "Coffin")
            show(pages, formatted)
            inspected = inspected + 1
            if inspected == #coffins then
                General.SetDialog = show
                SetRealGlobal("CastleTest.VisitedCrypt", true)
            end
        end
        runtime.Input = setmetatable({}, {__index = function(_, key)
            local pos = Event.GetPosition("Player")
            local target = inspected < #coffins and Event.GetPosition(coffins[inspected + 1] .. "Coffin")[1] or entrance[1]
            local aligned = math.abs(pos[1] - target) < 3
            if key == "Confirm" then return aligned and inspected < #coffins and Time.frameCount % 8 == 0 and 1 or 0 end
            local direction
            if aligned then direction = "Up"
            elseif pos[2] > 86 then direction = "Down"
            else direction = pos[1] < target and "Right" or "Left" end
            return key == direction and 2 or 0
        end})
        return
    elseif map == "castle_antechamber" then
        assert(not Map.HasPlayerBeenInMap("castle_stair_landing"))
        local returning = GetRealGlobal("CastleTest.Returning")
        local visitedCrypt = GetRealGlobal("CastleTest.VisitedCrypt")
        if visitedCrypt and not GetRealGlobal("CastleTest.Retraced") then
            returning = true
            SetRealGlobal("CastleTest.Returning", true)
        end
        runtime.Input = setmetatable({}, {__index = function(_, key)
            local pos = Event.GetPosition("Player")
            local direction
            if returning and Time.frameCount - entryFrame < 50 then
                assert(pos[1] >= 1055, "player entered the void beside the right-hand walkway")
                return key == "Left" and 2 or 0
            end
            local target = returning and 100 or (visitedCrypt and 540 or 1100)
            if math.abs(pos[1] - target) < 3 then direction = visitedCrypt and not returning and "Up" or "Down"
            elseif pos[2] < 760 then direction = "Up"
            else direction = pos[1] < target and "Right" or "Left" end
            return key == direction and 2 or 0
        end})
        return
    elseif map == "last_corridor" and GetRealGlobal("CastleTest.Returning") then
        assert(entrance[1] == 2280 and entrance[2] == 161)
        -- The entrance refills HP on every visit; at full HP that must stay silent.
        local i = 1
        while NewAudio.Exists("CollisionSoundChannel" .. i) do
            local channel = "CollisionSoundChannel" .. i
            assert(NewAudio.isStopped(channel) or NewAudio.GetAudioName(channel, false) ~= "hurtsound",
                "returning to the corridor played the hurt sound")
            i = i + 1
        end
        SetRealGlobal("CastleTest.Returning", false)
        SetRealGlobal("CastleTest.Retraced", true)
        runtime.Input = {Up = 2}
        return
    elseif map == "throne_room" then
        if audienceDeaths == nil then
            assert(GetRealGlobal("CastleTest.VisitedCrypt"))
            assert(GetRealGlobal("CastleTest.Retraced"))
            assert(NewAudio.GetPlayTime("StaticKeptAudio") > 1, "music restarted at the door")
        elseif not debugBattle then
            assert(deaths == (GetAlMightyGlobal("Overwork.Asgore.Deaths") or 0))
            assert(Player.GetWeapon() == "Real Knife" and Player.GetArmor() == "Cloudy Glasses")
            assert(Inventory.GetItemCount() == 8)
        end
        assert(Event.GetSprite("Asgore").spritename == "Overworld/Asgore/cloaked")
        local dialog, fight = General.SetDialog, General.SetBattle
        General.SetDialog = function(pages, formatted, portraits, atTop)
            assert(formatted, "Asgore's dialogue should use the native asterisk prefix")
            speeches = speeches + 1
            for i, line in ipairs(pages) do
                local name = portraits[i]:match("^Asgore/(.+)$")
                assert(name, "missing Asgore portrait")
                expressions[name] = true
                assert(line:find("[voice:v_fluffybuns]", 1, true))
            end
            local king = Event.GetPosition("Asgore")
            if fourthReturn then
                assert(speeches == 1 and pages[1]:find(russian and "остановись" or "stop", 1, true))
                assert(Event.IsMoving("Player") and Event.IsMoving("Asgore"))
                assert(Event.GetPosition("Player")[2] >= 240 and king[2] == 360)
            elseif speeches == approachSpeech + 1 then
                assert(Event.GetPosition("Player")[2] > entrance[2] + 70)
                assert(king[2] == 360 + deaths * 20 and Event.GetDirection("Asgore") == 2)
                local face = ({"attentive", "wistful", "stern", "downcast"})[deaths+1]
                assert(portraits[1] == "Asgore/" .. face)
            elseif returning then
                assert(speeches == 1 and king[2] == 360)
                local cues = russian and {"замёрз", "у окна", "у двери"} or {"cold", "window", "door"}
                assert(pages[1]:find(cues[deaths], 1, true))
            elseif speeches == 1 then
                assert(sawPan and Time.frameCount - entryFrame > 100)
                assert(king[2] - Misc.cameraY > 190 and king[2] - Misc.cameraY < 310)
            elseif speeches == 2 then
                assert(king[1] < 160 and Event.GetDirection("Asgore") == 4, "Asgore must face the unseen left window")
                atWindow = true
            elseif speeches == 3 then
                assert(king[1] == entrance[1] and king[2] - entrance[2] >= 280)
            elseif speeches == 4 then
                assert(glancedAway and Event.GetDirection("Asgore") == 2)
                local text = table.concat(pages, " ")
                local cues = russian and {"пророчество", "истребление", "Сноудин", "Тори"}
                    or {"prophecy", "extermination", "Snowdin", "Tori"}
                local start = 1
                for _, cue in ipairs(cues) do
                    local _, last = text:find(cue, start, true)
                    assert(last, cue)
                    start = last + 1
                end
            elseif speeches == 5 then
                assert(portraits[#pages] == "Asgore/shadowed")
                for _, name in ipairs({"attentive", "wistful", "smiling", "stern", "downcast", "shadowed"}) do
                    assert(expressions[name], "unused dialogue expression: " .. name)
                end
                assert(pages[#pages]:find(russian and "пройти дальше" or "go any further", 1, true))
                assert(Event.GetSprite("Asgore").spritename == "Overworld/Asgore/cloaked-stern")
            end
            local checked = 0
            runtime.OnTextAdvance = function(text, finished)
                if finished then return end
                checked = checked + 1
                assert(text.GetTextWidth() <= 417 and text.GetTextHeight() <= 120, pages[text.currentLine + 1])
            end
            dialog(pages, formatted, portraits, atTop)
            runtime.OnTextAdvance = nil
            assert(checked == #pages, "expected to measure every portrait page")
            atWindow = false
            if speeches == approachSpeech then approachStarted = true end
            if fourthReturn or speeches == approachSpeech + 1 then finalRead = true end
        end
        General.SetChoice = function() error("the soul transition should follow the final line directly") end
        General.SetBattle = function(name, mode, noFlee)
            assert(finalRead and heardVoice and speeches == (fourthReturn and 1 or approachSpeech + 1))
            local gap = Event.GetPosition("Asgore")[2] - Event.GetPosition("Player")[2]
            if fourthReturn then
                assert(movingFrames >= 6 and gap == 36 and Event.GetPosition("Asgore")[2] == 560)
            else
                assert(math.abs(gap - (100 - deaths * 17)) < 6)
            end
            assert(flashFrames >= 4 and flashFrames <= 9, "expected a brief Chara flash")
            assert(player.spritename == "FriskUT/13" and mode == "fast" and noFlee)
            assert(name == "Encounter Asgore")
            print("verified castle audience and battle")
            print("audience deaths " .. deaths)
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
            assert(pos[1] == entrance[1], "directional input steered the child off the path")
            if fourthReturn and speeches == 1 and not finalRead then
                local kingY = Event.GetPosition("Asgore")[2]
                local sprite = Event.GetSprite("Asgore").spritename
                assert(Event.GetDirection("Asgore") == 2 and
                    (sprite == "Overworld/Asgore/cloaked" or sprite == "Overworld/Asgore/down-step"))
                assert(pos[2] - Misc.cameraY > 160 and kingY + 132 - Misc.cameraY < 480)
                if previousChildY and pos[2] > previousChildY and kingY > previousKingY then
                    movingFrames = movingFrames + 1
                end
                previousChildY, previousKingY = pos[2], kingY
            elseif not fourthReturn and not approachStarted then
                assert(pos[2] == entrance[2], "child walked before the king finished speaking")
            end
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
        if key == "Confirm" then
            if fourthReturn and russian and movingFrames < 50 then return 0 end
            return speeches > 0 and Time.frameCount % 8 == 0 and 1 or 0
        end
        -- One run leaves the controls alone. The other tries to walk back and sideways.
        return russian and (key == "Down" or key == "Left") and 2 or 0
    end})
end
