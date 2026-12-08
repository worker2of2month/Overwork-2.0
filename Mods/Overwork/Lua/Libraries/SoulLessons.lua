-- The first time a SOUL takes over the heart, Chara stops the fight and says
-- what it does. Each explanation is shown once and remembered with the run history.
local history = require "AsgoreRunHistory"
local lessons = {}

local lines = {
    cyan = {
        "Голубая душа даёт рывок.\nНажми Z со стрелкой - и проскочишь\nсквозь бледные шипы.",
        "The cyan SOUL lends you a dash.\nPress Z with an arrow to slip\nthrough the pale thorns."
    },
    orange = {
        "Оранжевая душа не стоит на месте.\nОна скользит. Стрелки её ведут,\nно остановиться не выйдет.",
        "The orange SOUL never stands still.\nIt slides. The arrows steer it,\nbut you can't stop."
    },
    purple = {
        "Фиолетовая душа держит тебя\nна нитях. Вверх и вниз -\nперескочить на соседнюю.",
        "The purple SOUL ties you\nto the threads. Up and Down\nhop to the next one."
    },
    green = {
        "Зелёная душа даёт щит, стрелки его\nповорачивают. Жёлтый трезубец облетает\nи бьёт с противоположной стороны.",
        "The green SOUL shields you; the arrows\nturn it. A yellow trident circles you\nand strikes from the opposite side."
    },
    yellow = {
        "Жёлтая душа стреляет, пока\nдержишь Z. Сбей бутон,\nпока он не раскрылся.",
        "The yellow SOUL fires while\nyou hold Z. Shoot a bud\nbefore it opens."
    },
    yellow_barrier = {
        "Жёлтая душа стреляет, пока\nдержишь Z. Бей в раскалённый\nклинок: остальные отразят выстрел.",
        "The yellow SOUL fires while\nyou hold Z. Aim for the white-hot\nblade. The others deflect shots."
    },
    blue = {
        "Синяя душа тянет к полу.\nПрыжок - стрелкой прочь от него.\nУйди из-под трезубца до удара.",
        "The blue SOUL pulls you to the floor.\nThe arrow away from it jumps. Step\nout from under the trident in time."
    }
}
lessons.lines = lines

local function key(id)
    return "Overwork.Asgore.SoulLesson." .. id
end

function lessons.pending(id)
    return lines[id] ~= nil and not history.get(key(id))
end

-- Mark every explanation as seen, for replays that only test dodging.
function lessons.skipAll()
    for id in pairs(lines) do history.set(key(id), true) end
end

function lessons.forget()
    for id in pairs(lines) do history.set(key(id), nil) end
end

local function language()
    return GetLanguage and GetLanguage() == "en" and 2 or 1
end

-- Returns a controller whose update() reports true once the player has read the line.
-- The heart is frozen meanwhile; overrideAfter is the control override to restore.
function lessons.show(id, overrideAfter)
    local lang = language()
    local parts, text, hint = {}, nil, nil
    local function sprite(name, x, y, w, h, color)
        local s = CreateSprite(name, "Top")
        s.SetPivot(0, 0)
        s.MoveTo(x, y)
        if w then s.Scale(w, h) end
        if color then s.color32 = color end
        parts[#parts + 1] = s
        return s
    end
    -- A dialogue box across the top of the hall, above the king and the flower.
    local left, bottom, width, height = 32, 340, 576, 128
    sprite("px", left, bottom, width, height, {255, 255, 255})
    sprite("px", left + 3, bottom + 3, width - 6, height - 6, {0, 0, 0})
    local face = sprite("Mugshots/Chara/smile", left + 14, bottom + 42)
    face.Scale(0.5, 0.5)
    local name = CreateText("[font:uidialog][instant]" .. (lang == 1 and "Чара" or "Chara"),
                            {left + 14, bottom + 22}, 200, "Top")
    name.HideBubble()
    name.progressmode = "none"
    name.Scale(0.6, 0.6)
    name.color32 = {255, 0, 0}
    name.x = left + 14 + math.floor((70 - name.GetTextWidth() * 0.6) / 2)
    parts[#parts + 1] = name

    local copyLeft, copyWidth = left + 100, width - 116
    text = CreateText("[font:uidialog][voice:v_chara][color:ff0000]" .. lines[id][lang],
                      {copyLeft, bottom + height - 30}, 1200, "Top")
    text.HideBubble()
    text.progressmode = "none"
    local size = math.min(0.85, copyWidth / math.max(1, text.GetTextWidth()))
    text.Scale(size, size)
    parts[#parts + 1] = text

    Player.SetControlOverride(true)
    local readAt
    local controller = {}

    function controller.remove()
        for _, part in ipairs(parts) do
            if part.isactive then part.Remove() end
        end
        parts = {}
        if hint and hint.isactive then hint.Remove() end
        Player.SetControlOverride(overrideAfter == true)
    end

    function controller.update()
        if not text.isactive then
            controller.remove()
            return true
        end
        if not text.lineComplete then
            if Input.Cancel == 1 then text.SkipLine() end
            return false
        end
        if not readAt then
            readAt = Time.time
            hint = CreateText("[font:uidialog][instant]" .. (lang == 1 and "Z - дальше" or "Z - continue"),
                              {left + width - 112, bottom + 8}, 200, "Top")
            hint.HideBubble()
            hint.progressmode = "none"
            hint.Scale(0.55, 0.55)
            hint.color32 = {170, 170, 170}
        end
        -- A short pause keeps a held or mashed Z from skipping the explanation.
        if Time.time - readAt >= 0.35 and Input.Confirm == 1 then
            history.set(key(id), true)
            controller.remove()
            return true
        end
        return false
    end
    return controller
end

return lessons
