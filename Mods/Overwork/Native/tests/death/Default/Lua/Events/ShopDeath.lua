function EventPage0() end
function EventPage1()
    if GetAlMightyGlobal("enteredDeathShop") then
        assert(Player.GetHP()==7 and Player.GetGold()==32 and Map.GetName()=="shopdeath")
        print("lethal shop dialogue returned to the saved map")
        Misc.DestroyWindow()
        return
    end
    Player.SetHP(7)
    Player.SetGold(32)
    General.Save(true)
    General.EnterShop("death",true)
    error("old shop entry event resumed")
end
