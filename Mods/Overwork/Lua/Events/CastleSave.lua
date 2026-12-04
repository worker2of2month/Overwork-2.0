function EventPage1()
    Player.SetName("CHARA")
    if Player.GetLevel() ~= 20 then Player.SetLevel(20) end
    Player.Heal(Player.GetMaxHP())
    local line = GetLanguage() == "ru" and "Решимость." or "Determination."
    General.SetDialog({"[color:ff0000]" .. line}, true)
    General.Save()
end
