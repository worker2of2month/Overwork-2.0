local pages = {
    {1.7, "Раньше по вечерам я считал\nудары колокола.", "In the evenings, I used to count\nthe strokes of the bell."},
    {5.9, "Один удар - пора гасить огни.\nДва - кто-то возвращается домой.", "One stroke - lights out.\nTwo - someone was coming home."},
    {11.1, "Столько лет прошло...\nА я всё жду второго.", "After all these years...\nI still wait for the second."},
    {15.4, "Я всё ещё слушаю, дитя.", "I'm still listening, child."}
}

local function ease(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

return function(cloak, reveal)
    local elapsed, page = 0, 0
    local caption, lastLanguage, heart
    local x, y = cloak.x, cloak.y
    local backgroundAlpha = UI.background.alpha
    UI.Hide(true)
    UI.background.alpha = 0
    Arena.Hide()
    cloak.alpha = 0.12

    return function(lang)
        local before = elapsed
        elapsed = elapsed + Time.dt
        if Input.Cancel == 1 and elapsed < 18.2 then elapsed = 18.2 end
        local function crossed(time) return before < time and elapsed >= time end
        if crossed(0.32) and elapsed < 18.2 then Audio.PlaySound("asgore_intro_bell", 0.7) end
        if elapsed < 18.2 then
            while page < #pages and elapsed >= pages[page + 1][1] do
                page = page + 1
                lastLanguage = nil
            end
            if page > 0 and lang ~= lastLanguage then
                if caption then caption.Remove() end
                local line = pages[page][lang == "ru" and 2 or 3]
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
