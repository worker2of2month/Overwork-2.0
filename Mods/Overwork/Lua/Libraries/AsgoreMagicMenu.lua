local menu = {}
local state = "ASGOREMAGIC"
local selection, options = 1, {}
local page, pages = 1, 1
local visuals, portrait, speaker = {}, nil, nil
local faceLanguage
local paused, locale
local wasAtFullHP, wasBurning
local charaRed = {255, 0, 0}
local turnUnits = {
    ru = {"ход", "хода", "хода", "хода", "ходов"},
    en = {"turn", "turns", "turns", "turns", "turns"}
}

local function label(content, x, y, maxWidth, scale, color)
    local t = CreateText("[font:uidialog][instant]" .. content, {x, y}, 1200, "Top")
    t.HideBubble()
    t.progressmode = "NONE"
    local size = math.min(scale, maxWidth / math.max(1, t.GetTextWidth()))
    t.Scale(size, size)
    t.color32 = color
    return t
end

local function clearMenu()
    for _, object in ipairs(visuals) do object.Remove() end
    visuals = {}
end

local function showFace(left, top)
    local lang = GetLanguage()
    if portrait and faceLanguage == lang then return end
    if not portrait then
        portrait = CreateSprite("Mugshots/Chara/smile", "Top")
        portrait.SetPivot(0, 0)
        portrait.Scale(0.5, 0.5)
        portrait.MoveTo(left, top - 69)
    else
        speaker.Remove()
    end
    speaker = label(lang == "ru" and "Чара" or "Chara", left, top - 83, 70, 0.67, charaRed)
    speaker.x = left + math.floor((70 - speaker.GetTextWidth() * speaker.xscale) / 2)
    faceLanguage = lang
end

local function hideFace()
    if not portrait then return end
    portrait.Remove()
    speaker.Remove()
    portrait, speaker = nil, nil
end

local function drawMenu(details)
    clearMenu()
    locale = GetLanguage()
    wasAtFullHP = Player.hp >= Player.maxhp
    local ru = locale == "ru"
    local turnMessage, barrierTitle
    options, turnMessage, pages, barrierTitle = AsgoreMagicOptions(page)
    local left = math.floor(Arena.currentx - 262)
    local top = math.floor(Arena.currenty + Arena.currentheight - 22)
    local hintColor = {206, 203, 208}
    if details then
        local spell = options[selection]
        showFace(left, top)
        local copy = left + 85
        visuals[1] = label(spell.label, copy, top, 305, 1, {255, 255, 255})
        visuals[2] = label(spell.cost .. " HATE", left + 407, top, 118, 0.9, hintColor)
        visuals[3] = label(spell.description, copy, top - 36, 438, 0.85, charaRed)
        visuals[4] = label(spell.reason or (ru and "Z - Применить" or "Z - Cast"), copy, top - 96, 322, 0.8,
                           spell.charaSpeaking and charaRed or hintColor)
        visuals[5] = label(ru and "X - Назад" or "X - Back", left + 418, top - 96, 105, 0.75, hintColor)
        return
    end
    local title = ru and "Магия" or "Magic"
    local keys = ru and "Z - Описание   X - Назад" or "Z - Details   X - Back"
    if pages > 1 then
        title = page == 2 and (barrierTitle or (ru and "Магия корней" or "Root magic")) or title
        title = title .. "  " .. page .. "/" .. pages
        keys = ru and "C - Страница   Z - Описание   X - Назад" or "C - Page   Z - Details   X - Back"
    end
    local headerWidth = pages > 1 and 214 or 292
    visuals[1] = label(turnMessage or title, left, top, headerWidth, 0.8,
                       turnMessage and charaRed or {255, 170, 172})
    visuals[2] = label(keys, left + headerWidth + 12, top, 511 - headerWidth, 0.75, hintColor)
    for i, option in ipairs(options) do
        local x = left + (i - 1) % 2 * 268
        local y = top - 26 - math.floor((i - 1) / 2) * 24
        local color = option.available and {255, 255, 255} or {165, 155, 163}
        if i == selection then
            local heart = CreateSprite("ut-heart", "Top")
            heart.color32 = {255, 26, 48}
            heart.MoveTo(x + 5, y + 9)
            visuals[#visuals + 1] = heart
        end
        local name = option.label
        if option.cooldown and option.cooldown > 0 then
            local unit = turnUnits[ru and "ru" or "en"][option.cooldown]
            name = ("%s (%d %s)"):format(name, option.cooldown, unit)
        end
        visuals[#visuals + 1] = label(name, x + 23, y, 154, 1, color)
        visuals[#visuals + 1] = label(option.cost .. " HATE", x + 198, y + 3, 62, 0.72, color)
    end
end

function menu.open()
    selection = 1
    local _, _, count = AsgoreMagicOptions()
    page = count
    State(state)
end

function menu.enteringState(next, old)
    if next == "PAUSE" then
        paused = true
        return
    end
    paused = false
    if next == old then return end
    if old == state or old == "ASGORESPELL" then clearMenu() end
    if old == "ASGORESPELL" then hideFace() end
    if next == state or next == "ASGORESPELL" then drawMenu(next == "ASGORESPELL") end
end

function menu.update(burning)
    if paused then return end
    local current = GetCurrentState()
    local details = current == "ASGORESPELL"
    if current ~= state and not details then return end
    if GetLanguage() ~= locale or wasAtFullHP ~= (Player.hp >= Player.maxhp) or wasBurning ~= burning then
        wasBurning = burning
        drawMenu(details)
    end
    if details then
        if Input.Cancel == 1 then
            State(state)
        elseif Input.Confirm == 1 and options[selection].available then
            if UseAsgoreMagic(options[selection].id) then Audio.PlaySound("menuconfirm")
            else drawMenu(true) end
        end
        return
    end
    if Input.Cancel == 1 then
        -- ACTIONSELECT processes Confirm again after this frame's transition.
        if Input.Confirm ~= 1 then State("ACTIONSELECT") end
    elseif Input.Menu == 1 and pages > 1 then
        page = page % pages + 1
        selection = 1
        Audio.PlaySound("menumove")
        drawMenu()
    elseif Input.Confirm == 1 then
        Audio.PlaySound("menuconfirm")
        State("ASGORESPELL")
    else
        local index = selection - 1
        local column = index % 2
        if Input.Left == 1 or Input.Right == 1 then
            local other = index + 1 - 2 * column
            if other < #options then index = other end
        elseif Input.Up == 1 or Input.Down == 1 then
            local rows = math.ceil((#options - column) / 2)
            local delta = Input.Up == 1 and -1 or 1
            index = 2 * ((math.floor(index / 2) + delta) % rows) + column
        end
        if index + 1 ~= selection then
            selection = index + 1
            Audio.PlaySound("menumove")
            drawMenu()
        end
    end
end

return menu
