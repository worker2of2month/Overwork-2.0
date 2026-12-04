local cueTimes = {1.7, 5.9, 11.1, 15.4}
local firstIntro = {
    {"Раньше по вечерам я считал\nудары колокола.", "In the evenings, I used to count\nthe strokes of the bell."},
    {"Один удар - пора гасить огни.\nДва - кто-то возвращается домой.", "One stroke - lights out.\nTwo - someone was coming home."},
    {"Столько лет прошло...\nА я всё жду второго.", "After all these years...\nI still wait for the second."},
    {"Я всё ещё слушаю, дитя.", "I'm still listening, child."}
}

local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

local function startButtonBreak(setBattleButtons)
    local act, mercy, item = UI.actbtn, UI.mercybtn, UI.itembtn
    local actX, mercyX, itemX = act.absx, mercy.absx, item.absx
    local age, shattered, finalItemX = 0, false, nil
    UI.Hide(true)
    for _, button in ipairs({UI.fightbtn, act, item, mercy}) do button.alpha = 1 end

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
        if age < 3.25 and not skip then return false end
        UI.Hide(true)
        return true
    end
end

return function(cloak, reveal, pages, setBattleButtons)
    pages = pages or firstIntro
    local elapsed, page = 0, 0
    local caption, lastLanguage, heart
    local x, y = cloak.x, cloak.y
    local backgroundAlpha = UI.background.alpha
    local updateButtons = startButtonBreak(setBattleButtons)
    UI.background.alpha = 0
    Arena.Hide()
    cloak.alpha = 0

    return function(lang)
        local skipIntro = Input.Menu == 1
        if updateButtons then
            if not updateButtons(skipIntro) then return false end
            updateButtons = nil
        end
        local before = elapsed
        elapsed = elapsed + Time.dt
        if skipIntro and elapsed < 18.2 then
            elapsed = 18.2
        elseif caption and caption.lineComplete and Input.Confirm == 1 then
            elapsed = math.max(elapsed, cueTimes[page + 1] or 18.2)
        end
        UI.background.alpha = backgroundAlpha * ease(elapsed / 1.35)
        local function crossed(time) return before < time and elapsed >= time end
        if crossed(0.32) and elapsed < 18.2 then Audio.PlaySound("asgore_intro_bell", 0.7) end
        if elapsed < 18.2 then
            while page < #cueTimes and elapsed >= cueTimes[page + 1] do
                page = page + 1
                lastLanguage = nil
            end
            if page > 0 and lang ~= lastLanguage then
                if caption then caption.Remove() end
                local line = pages[page][lang == "ru" and 1 or 2]
                caption = CreateText("[font:uidialog][voice:v_fluffybuns]" .. line, {0, 113}, 620, "Top")
                caption.HideBubble()
                caption.progressmode = "none"
                caption.x = math.floor((640 - caption.GetTextWidth()) / 2)
                lastLanguage = lang
            end
        elseif caption then
            caption.Remove()
            caption = nil
        end

        if elapsed < 19.65 then
            local zoom = 1.28 - 0.28 * ease((elapsed - 18.65) / 1.5)
            cloak.Scale(zoom, zoom)
            cloak.MoveTo(320 + (x - 320) * zoom, y - 58 * (zoom - 1) / 0.28)
            cloak.alpha = (0.12 + 0.88 * ease(elapsed / 1.35)) * (1 - ease((elapsed - 19.45) / 0.2))
        end
        if crossed(18.5) then
            heart = CreateSprite("ut-heart", "Top")
            heart.color32 = {255, 24, 40}
            Audio.PlaySound("BeginBattle1", 0.45)
        end
        if heart then
            local travel = ease((elapsed - 19.05) / 1.1)
            local target = UI.fightbtn
            heart.MoveTo(320 + (target.absx + 16 - 320) * travel,
                         130 + (target.absy + 19 - 130) * travel + 55 * math.sin(math.pi * travel))
            heart.alpha = elapsed >= 19.05 and 1 or 1 - math.floor((elapsed - 18.5) * 11) % 2
        end
        if crossed(19.65) then
            reveal()
            Audio.PlaySound("spearswing", 0.36)
        end
        if elapsed >= 19.65 then
            local lift = 11 * (1 - ease((elapsed - 19.65) / 0.5))
            asgoreSpear.y, asgoreLeftForearm.y, asgoreRightForearm.y = lift, lift, lift
        end
        if elapsed < 20.15 then return false end
        heart.Remove()
        Arena.Show()
        UI.background.alpha = backgroundAlpha
        UI.Hide(false)
        Audio.PlaySound("hammerhit", 0.49)
        return true
    end
end
