local menu = {}
local state = "ASGOREMAGIC"
local selection, options = 1, {}
local visuals, portrait, speaker = {}, nil, nil
local faceLanguage
local reading, paused, locale = false, false, nil
local wasAtFullHP

local function label(content, x, y, maxWidth, scale, color)
    local t = CreateText("[font:uidialog][instant]" .. content, {x, y}, 640, "Top")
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

local function showFace()
    local lang = GetLanguage()
    if portrait and faceLanguage == lang then return end
    local left = math.floor(Arena.currentx - 262)
    local above = math.floor(Arena.currenty + Arena.currentheight + 12)
    if not portrait then
        portrait = CreateSprite("Mugshots/Chara/thinking", "Top")
        portrait.SetPivot(0, 0)
        portrait.Scale(0.5, 0.5)
        portrait.MoveTo(left, above + 12)
    else
        speaker.Remove()
    end
    speaker = label(lang == "ru" and "Чара" or "Chara", left, above, 70, 0.9, {255, 255, 255})
    speaker.x = left + math.floor((70 - speaker.GetTextWidth() * speaker.xscale) / 2)
    faceLanguage = lang
end

local function hideFace()
    if not portrait then return end
    portrait.Remove()
    speaker.Remove()
    portrait, speaker = nil, nil
end

local function drawMenu(reason)
    clearMenu()
    locale = GetLanguage()
    wasAtFullHP = Player.hp >= Player.maxhp
    local ru = locale == "ru"
    options = {{label = ru and "Туториал" or "Tutorial"}}
    local spells, turnMessage = AsgoreMagicOptions()
    for _, spell in ipairs(spells) do options[#options + 1] = spell end
    local charge = AsgoreMagicCharge()
    local left = math.floor(Arena.currentx - 262)
    local top = math.floor(Arena.currenty + Arena.currentheight - 22)
    local title = ru and "Магия" or "Magic"
    visuals[1] = label(reason or turnMessage or title, left, top, 392, 0.8, {255, 170, 172})
    visuals[2] = label(ru and "X - Назад" or "X - Back", left + 418, top, 104, 0.75, {206, 203, 208})

    local pageSize = 8 -- Two columns of four choices inside the battle box.
    local first = selection - (selection - 1) % pageSize
    for i = first, math.min(first + pageSize - 1, #options) do
        local option = options[i]
        local x = left + (i - first) % 2 * 268
        local y = top - 26 - math.floor((i - first) / 2) * 24
        local available = option.available ~= false and (not option.cost or charge >= option.cost)
        local color = available and {255, 255, 255} or {165, 155, 163}
        if i == selection then
            local heart = CreateSprite("ut-heart", "Top")
            heart.color32 = {255, 26, 48}
            heart.MoveTo(x + 5, y + 9)
            visuals[#visuals + 1] = heart
        end
        visuals[#visuals + 1] = label(option.label, x + 23, y, 154, 1, color)
        if option.cost then
            visuals[#visuals + 1] = label(option.cost .. " HATE", x + 198, y + 3, 62, 0.72, color)
        end
    end
end

local function openTutorial()
    BattleDialog(AsgoreTutorialPages())
    reading = true
    showFace()
end

function menu.isReadingTutorial()
    return reading
end

function menu.open()
    selection = 1
    State(state)
end

function menu.enteringState(next, old)
    if next == "PAUSE" then
        paused = true
        return
    end
    paused = false
    if next == old then return end
    if reading and old == "DIALOGRESULT" then
        reading = false
        hideFace()
        if next == "ENEMYDIALOGUE" then
            next = state
            State(state)
        end
    end
    if old == state then clearMenu() end
    if next == state then drawMenu() end
end

function menu.update()
    if paused then return end
    local current = GetCurrentState()
    if reading and current == "DIALOGRESULT" then
        showFace()
        if Input.Cancel == 1 then State(state) end
        return
    end
    if current ~= state then return end
    if GetLanguage() ~= locale or wasAtFullHP ~= (Player.hp >= Player.maxhp) then drawMenu() end
    if Input.Cancel == 1 then
        -- ACTIONSELECT processes Confirm again after this frame's transition.
        if Input.Confirm ~= 1 then State("ACTIONSELECT") end
    elseif Input.Confirm == 1 then
        if selection == 1 then
            Audio.PlaySound("menuconfirm")
            openTutorial()
        else
            local option = options[selection]
            local used, reason = UseAsgoreMagic(option.id)
            if used then Audio.PlaySound("menuconfirm")
            else drawMenu(reason or option.reason) end
        end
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
