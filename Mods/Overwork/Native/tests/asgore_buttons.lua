dofile(UTPRModRoot .. "/Lua/Encounters/Encounter Asgore.lua")
local startBattle, updateBattle = EncounterStarting, Update
local mercyX

function EncounterStarting()
    startBattle()
    assert(Player.lv == 20 and Player.hp == 99 and Player.maxhp == 99)
    assert(Player.atk == 48 and Player.def == 14)
    assert(UI.hatebtn == nil and not pcall(SetAction, "HATE"))
    assert(UI.fightbtn.absx == 32 and UI.actbtn.alpha == 0 and UI.itembtn.absx == 265)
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
    {"ITEM", "Right"}, {"MERCY", "Confirm"}, {"MERCYMENU", "Cancel"},
    {"MERCY", "Right"}, {"FIGHT", "Left"}, {"MERCY", "replace"},
    {"HATE", "Right"}, {"FIGHT", "Left"}, {"HATE", "Left"}, {"ITEM", "Right"}, {"HATE", "Confirm"}
}
local step, readMessage = 0, false
function Update()
    local wasIntro = GetCurrentState() == "ASGOREINTRO"
    updateBattle()
    if wasIntro then
        if Time.frameCount == 10 then key("Cancel") else rawset(Input, "Cancel", 0) end
        return
    end
    if Time.frameCount < 40 then return end
    for _, name in ipairs({"Left", "Right", "Confirm", "Cancel"}) do rawset(Input, name, 0) end
    step = step + 1
    if steps[step] then
        local expected, input = table.unpack(steps[step])
        if GetCurrentState() == "ACTIONSELECT" then expectAction(expected)
        else assert(GetCurrentState() == expected, GetCurrentState()) end
        if input == "replace" then
            local slot, x, y = UI.mercybtn, Player.absx, Player.absy
            ShowHateButton()
            ShowHateButton()
            assert(UI.hatebtn == slot and UI.mercybtn == nil and not pcall(SetAction, "MERCY"))
            assert(Player.absx == x and Player.absy == y)
            expectAction("HATE")
        else
            key(input)
        end
    elseif GetCurrentState() == "DIALOGRESULT" then
        readMessage = true
        if step % 5 == 0 then key("Confirm") end
    else
        assert(readMessage and Inventory.ItemCount == 1)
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
