-- Appended to the staged final encounter after its original functions are defined.
local update, input = Update, setmetatable({}, {__index = Input})
local close = Misc.DestroyWindow
function Misc.DestroyWindow()
    assert((GetAlMightyGlobal("CrateYourFrisk") == true) == chooseFight)
    print("completed story ending", chooseFight and "FIGHT" or "MERCY")
    close()
end
function Update()
    if GetCurrentState() == "DEFENDING" then
        input.Left = chooseFight and Player.absx > 165 and 2 or 0
        input.Right = not chooseFight and Player.absx < 475 and 2 or 0
        input.Confirm = Time.frameCount % 6 == 0 and 1 or 0
        Input = input
        Wave[1].Input = input
    end
    update()
end
