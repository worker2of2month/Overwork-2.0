dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local startBattle, updateBattle = EncounterStarting, Update
local mercyX
local createText, caption, captionAge, page = CreateText, nil, 0, 0

function CreateText(content, ...)
    local text = createText(content, ...)
    if GetCurrentState() == "ASGOREINTRO" and type(content) == "string" and content:find("[voice:", 1, true) then
        if page > 0 then assert(captionAge >= 25, "holding text skip advanced the caption") end
        caption, captionAge, page = text, 0, page + 1
    end
    return text
end

function EncounterStarting()
    startBattle()
    assert(Player.lv == 20 and Player.hp == 99 and Player.maxhp == 99)
    assert(Player.atk == 48 and Player.def == 14)
    assert(Player.weapon == "Real Knife" and Player.weaponatk == 99)
    assert(Player.armor == "The Locket" and Player.armordef == 99)
    assert(UI.hatebtn == nil and not pcall(SetAction, "HATE"))
    local right = 0
    for _, name in ipairs({"fight", "act", "item", "mercy"}) do
        local b = UI[name .. "btn"]
        assert(b.alpha == 1 and b.spritename == "UI/LastStand/" .. name .. "_0", name)
        assert(b.absx >= right, "opening buttons overlap")
        right = b.absx + b.width * b.xscale
    end
    mercyX = UI.mercybtn.absx
    assert(mercyX == 499)
    Inventory.SetInventory({"Monster Candy"})
end

local function key(name) rawset(Input, name, 1) end
local function expectAction(name)
    assert(GetCurrentState() == "ACTIONSELECT", GetCurrentState())
    assert(UI.GetCurrentButton() == name, UI.GetCurrentButton())
    local button = UI[name:lower() .. "btn"]
    assert(button.spritename == "UI/LastStand/" .. name:lower() .. "_1")
    assert(Player.absx == button.absx + 16 and Player.absy == button.absy + 19)
end

local steps = {
    {"FIGHT", "Confirm"}, {"ENEMYSELECT", "Cancel"},
    {"FIGHT", "Right"}, {"ITEM", "Left"}, {"FIGHT", "Right"},
    {"ITEM", "Confirm"}, {"ITEMMENU", "Cancel"},
    {"ITEM", "Right"},
    {"HATE", "Right"}, {"FIGHT", "Left"}, {"HATE", "Left"}, {"ITEM", "Right"}, {"HATE", "Confirm"}
}
local step, openedMagic = 0, false
function Update()
    local wasIntro = GetCurrentState() == "ASGOREINTRO"
    if GetCurrentState() == "ASGOREMAGIC" then
        openedMagic = true
        rawset(Input, "Confirm", 0)
        key("Cancel")
        updateBattle()
        return
    end
    updateBattle()
    if wasIntro then
        if caption and caption.isactive then
            captionAge = captionAge + 1
            if captionAge == 5 then assert(caption.lineComplete, "text skip did not reveal the current caption") end
            rawset(Input, "Cancel", captionAge == 2 and 1 or (captionAge > 2 and captionAge < 20 and 2 or 0))
            rawset(Input, "Confirm", captionAge == 25 and 1 or 0)
        else
            rawset(Input, "Cancel", Time.frameCount == 10 and 1 or 0)
            rawset(Input, "Confirm", 0)
        end
        return
    end
    if step == 0 then
        -- Four narration lines over the intro theme, then Asgore's four.
        assert(page == 8 and Time.frameCount < 800, "manually advancing the eight opening captions failed")
        assert(UI.actbtn.alpha == 0 and UI.mercybtn == nil and UI.hatebtn.absx == mercyX)
        assert(UI.itembtn.absx == 265 and UI.hatebtn.alpha == 1)
        assert(not pcall(SetAction, "MERCY"))
    end
    for _, name in ipairs({"Left", "Right", "Confirm", "Cancel"}) do rawset(Input, name, 0) end
    step = step + 1
    if steps[step] then
        local expected, input = table.unpack(steps[step])
        if GetCurrentState() == "ACTIONSELECT" then expectAction(expected)
        else assert(GetCurrentState() == expected, GetCurrentState()) end
        key(input)
    else
        assert(openedMagic and Inventory.ItemCount == 1)
        expectAction("HATE")
        UI.DisableButton("HATE")
        SetAction("HATE")
        expectAction("FIGHT")
        UI.Hide(true)
        assert(UI.hatebtn.alpha == 0)
        UI.Reset()
        assert(UI.actbtn.alpha == 0)
        SetAction("FIGHT")
        SetAction("ACT")
        expectAction("ITEM")
        assert(UI.hplabel.spritename == "UI/spr_hpname_0" and UI.hplabel.pixeloutlinewidth == 2)
        for _, label in ipairs({UI.namelv, UI.hptext}) do
            for _, letter in ipairs(label.GetLetters()) do assert(letter.pixeloutlinewidth == 2) end
        end
        assert(UI.hpbar.background.spritename == "UI/LastStand/hp_empty")
        assert(UI.hpbar.fill.spritename == "UI/LastStand/hp_full")
        assert(UI.hpbar.currentFill == Player.hp / Player.maxhp)
        SetAction("HATE")
        expectAction("HATE")
        assert(UI.hatebtn.absx == mercyX and UI.hatebtn.alpha == 1 and UI.mercybtn == nil)
        print("three Asgore buttons and MERCY replacement verified")
        State("DONE")
    end
end
