local pages = {
    ru = {
        "Один удар.[w:8] Пора гасить лампы.",
        "Я всегда оставлял свет у двери.\nДаже когда дети уже спали.",
        'Сын подшучивал надо мной.\n"Папа, мы ведь уже все дома!"',
        "Посиди со мной минутку, дитя.\nПослушаем, будет ли второй."
    },
    en = {
        "One bell.[w:8] Time to put out the lamps.",
        "I always left a light by the door.\nEven after the children fell asleep.",
        "My son used to tease me.\n\"Dad, we're all home already!\"",
        "Sit with me a minute, child.\nLet's listen for the second bell."
    }
}

return function()
    UI.Hide(true)
    Arena.Hide()
    UI.background.alpha = 0
    local volume = NewAudio.GetVolume("src")
    local elapsed, page = 0, 1
    local caption, captionLanguage, fade, lastBellAt

    return function(lang)
        local before = elapsed
        elapsed = elapsed + Time.dt
        if before < 1.4 then
            local t = math.max(0, math.min(1, (elapsed - 0.2) / 1.2))
            SetAsgorePlantedTrident(t * t * (3 - 2 * t), t * 0.25)
            NewAudio.SetVolume("src", volume * (1 - t))
            if elapsed >= 1.4 then
                NewAudio.Stop("src")
                NewAudio.SetVolume("src", volume)
                Audio.PlaySound("hammerhit", 0.30)
            end
        end
        if before < 1.9 and elapsed >= 1.9 then Audio.PlaySound("asgore_intro_bell", 0.58) end
        if elapsed < 2.55 then return false end

        if caption and not caption.isactive then
            caption = nil
            page = page + 1
        end
        local line = pages[lang][page]
        if line then
            if not caption or captionLanguage ~= lang then
                if caption then caption.Remove() end
                caption = CreateText("[font:uidialog][effect:none][voice:" .. enemies[1].voice .. "]" .. line,
                                     {0, 135}, 596, "Top")
                caption.HideBubble()
                caption.progressmode = "manual"
                caption.x = math.floor((640 - caption.GetTextWidth()) / 2)
                captionLanguage = lang
            end
            return false
        end

        if not fade then
            Audio.PlaySound("asgore_intro_bell", 0.46)
            lastBellAt = elapsed
            fade = CreateSprite("px", "Top")
            fade.MoveTo(320, 240)
            fade.Scale(640, 480)
            fade.color32 = {0, 0, 0}
        end
        fade.alpha = math.max(0, math.min(1, (elapsed - lastBellAt - 0.75) / 1.5))
        return elapsed - lastBellAt >= 2.6
    end
end
