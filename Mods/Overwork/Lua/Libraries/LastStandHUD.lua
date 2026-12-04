return function()
    UI.SetStatusSkin("UI/spr_hpname_0", "UI/LastStand/hp_empty", "UI/LastStand/hp_full", "outline", 2)
    for _, name in ipairs({"FIGHT", "ACT", "ITEM", "MERCY"}) do
        local button = UI[name:lower() .. "btn"]
        UI.ConfigureButton(name, "UI/LastStand/" .. name:lower() .. "_", button.absx)
    end
end
