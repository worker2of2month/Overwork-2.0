-- The opening, on the plain battle screen. Asgore stands in his cloak while
-- Audio/Intro.wav (17.2 s) plays and four narration lines open its four
-- phrases. When the theme cuts off he speaks in his battle speech bubble,
-- then he breaks MERCY and ACT,
-- the heart drops onto FIGHT and the battle starts.
local narration = {
    {"Пахнет пеплом и цветами.", "It smells of ash and flowers."},
    {"Барьер совсем близко.", "The barrier is very close now."},
    {"Остался только Азгор.", "Only Asgore remains."},
    {"Похоже, путь подходит к концу.", "Your journey is nearly over."}
}
local narrationCues, themeEnd = {0.8, 5.05, 9.3, 13.55}, 16.75
local speechStart, speechStep = 17.1, 3.6
-- After the buttons break: the heart, its flight to FIGHT, the reveal, the end.
local heartAt, travelAt, revealAt, introEnd = 0.15, 0.7, 1.3, 1.8
local firstIntro = {
    {"Я не раз думал о том, чтобы сдаться.", "More than once,\nI thought about giving up."},
    {"Опустить трезубец и ждать, что будет.", "Lowering my trident\nand waiting for whatever came."},
    {"Но тогда тебя встретил бы\nкто-то из моего народа.", "But then one of my people\nwould have to face you."},
    {"Поэтому сдаться я не могу.", "That's why I can't give up."}
}
-- Lua text is placed by its first baseline, while the engine's battle box and
-- speech bubbles place theirs by the top of the line. The box prints at
-- (53, 201) in uidialog, whose baseline is 18; a bubble prints 34 px right of
-- its corner and 14 below it, in the monster font with a baseline of 12.
local boxTextX, boxTextY = 53.9, 182.9
local bubbleImage, bubbleHeight = "UI/SpeechBubbles/rightwide", 104
local bubbleTextX, bubbleTextY, bubbleWrap = 34.9, -26.1, 194

local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

local function startButtonBreak(setBattleButtons)
    local act, mercy, item = UI.actbtn, UI.mercybtn, UI.itembtn
    local actX, mercyX, itemX = act.absx, mercy.absx, item.absx
    local age, shattered, finalItemX = 0, false, nil

    return function(skip)
        age = age + Time.dt
        if age < 0.75 and not skip then
            local shake = math.floor(3 * ease((age - 0.35) / 0.4) * math.sin(age * 85))
            act.absx, mercy.absx = actX + shake, mercyX - shake
            return false
        end
        if not shattered then
            act.absx, mercy.absx = actX, mercyX
            if not skip then
                Audio.PlaySound("heartbeatbreaker", 0.65)
                act.Dust(false)
                mercy.Dust(false)
            end
            shattered = true
        end
        if age < 2.55 and not skip then return false end
        if not finalItemX then
            setBattleButtons()
            finalItemX = item.absx
        end
        local arrival = skip and 1 or ease((age - 2.55) / 0.4)
        item.absx = itemX + (finalItemX - itemX) * arrival
        UI.hatebtn.alpha = arrival
        return age >= 3.25 or skip
    end
end

return function(cloak, reveal, pages, setBattleButtons)
    pages = pages or firstIntro
    local cues = {}
    for i, cue in ipairs(narrationCues) do cues[i] = cue end
    for i = 1, #pages do cues[#cues + 1] = speechStart + (i - 1) * speechStep end
    local storyEnd = speechStart + #pages * speechStep

    local elapsed, page, broken = 0, 0, nil
    local caption, lastLanguage, heart, themeStarted
    local backgroundAlpha = UI.background.alpha
    local soulAlpha = Player.sprite.alpha
    local updateButtons = startButtonBreak(setBattleButtons)
    UI.background.alpha = 0
    UI.Hide(false)
    Arena.Show()
    Arena.ResizeImmediate(565, 130)
    Player.sprite.alpha = 0
    cloak.alpha = 0

    local bubble

    local function dropCaption()
        if caption then caption.Remove() end
        if bubble then bubble.Remove() end
        caption, bubble, lastLanguage = nil, nil, nil
    end

    -- Asgore's speech bubble, where the battle puts it: right of his sprite
    -- and level with its middle.
    local function placeBubble()
        local king = enemies[1]
        local body = king.monstersprite
        -- The encounter's SetBubbleOffset pulls the balloon in from his wide hitbox.
        local x = math.floor(body.absx + math.abs(body.width * body.xscale) / 2 + 5 + (king.__utprBubbleX or 0) + 0.5)
        local y = math.floor(body.absy + bubbleHeight / 2 + (king.__utprBubbleY or 0) + 0.5)
        bubble.MoveToAbs(x, y)
        caption.MoveTo(x + bubbleTextX, y + bubbleTextY)
    end

    local function showPage(lang)
        dropCaption()
        local ru = lang == "ru"
        if page <= #narration then
            caption = CreateText("[font:uidialog][effect:twitch][voice:uifont]* " .. narration[page][ru and 1 or 2],
                                 {boxTextX, boxTextY}, 536, "Top")
        else
            -- The captions' line breaks were set for the box; the bubble wraps on its own.
            local line = pages[page - #narration][ru and 1 or 2]:gsub("\n", " ")
            -- As before any enemy speech, the box narrows to the bullet board.
            Arena.Resize(155, 130)
            -- Above Asgore's sprites, below its own text.
            bubble = CreateSprite(bubbleImage, "BelowPlayer")
            bubble.SetPivot(0, 1)
            caption = CreateText("[font:monster][effect:none][voice:v_fluffybuns]" .. line, {0, 0}, bubbleWrap, "Top")
        end
        caption.HideBubble()
        caption.progressmode = "none"
        if bubble then placeBubble() end
        lastLanguage = lang
    end

    -- Narration, the theme and the speech.
    local function updateStory(lang, skip)
        if skip then
            elapsed = storyEnd
            NewAudio.Stop("src")
        elseif caption and caption.lineComplete and Input.Confirm == 1 then
            local cue = cues[page + 1] or storyEnd
            if cue > elapsed then
                elapsed = cue
                -- Keep the theme on the phrase the next line opens.
                if cue < themeEnd and Audio.isPlaying then
                    NewAudio.SetPlayTime("src", cue)
                elseif Audio.isPlaying then
                    NewAudio.Stop("src")
                end
            end
        end
        UI.background.alpha = backgroundAlpha * ease(elapsed / 1.35)
        cloak.alpha = 0.12 + 0.88 * ease(elapsed / 1.35)
        if elapsed >= storyEnd then
            dropCaption()
            return true
        end
        local due = 0
        while due < #cues and elapsed >= cues[due + 1] do due = due + 1 end
        if due ~= page then
            page = due
            lastLanguage = nil
        end
        -- The last narration line clears as the theme cuts off.
        local silent = page == #narration and elapsed >= themeEnd
        if page == 0 or silent then
            if caption then dropCaption() end
        elseif lang ~= lastLanguage then
            showPage(lang)
        elseif bubble then
            placeBubble()
        end
        return false
    end

    return function(lang)
        local skipIntro = Input.Menu == 1
        if not themeStarted then
            themeStarted = true
            if not skipIntro then NewAudio.PlayMusic("src", "Intro", false, NewAudio.GetVolume("src")) end
        end
        if not broken then
            if elapsed < storyEnd then
                elapsed = elapsed + Time.dt
                if not updateStory(lang, skipIntro) then return false end
            end
            if not updateButtons(skipIntro) then return false end
            broken = 0
        end

        local before = broken
        broken = broken + Time.dt
        local function crossed(time) return before < time and broken >= time end
        if crossed(heartAt) then
            heart = CreateSprite("ut-heart", "Top")
            heart.color32 = {255, 24, 40}
            Audio.PlaySound("BeginBattle1", 0.45)
        end
        if heart then
            local travel = ease((broken - travelAt) / 1.1)
            local target = UI.fightbtn
            heart.MoveTo(320 + (target.absx + 16 - 320) * travel,
                         160 + (target.absy + 19 - 160) * travel + 55 * math.sin(math.pi * travel))
            heart.alpha = broken >= travelAt and 1 or 1 - math.floor((broken - heartAt) * 11) % 2
        end
        if broken < revealAt then
            cloak.alpha = 1 - ease((broken - revealAt + 0.2) / 0.2)
        end
        if crossed(revealAt) then
            cloak.alpha = 0
            reveal()
            Audio.PlaySound("spearswing", 0.36)
        end
        if broken >= revealAt then
            local lift = 11 * (1 - ease((broken - revealAt) / 0.5))
            asgoreSpear.y, asgoreLeftForearm.y, asgoreRightForearm.y = lift, lift, lift
        end
        if broken < introEnd then return false end
        heart.Remove()
        Player.sprite.alpha = soulAlpha
        UI.background.alpha = backgroundAlpha
        UI.Hide(false)
        Audio.PlaySound("hammerhit", 0.49)
        return true
    end
end
