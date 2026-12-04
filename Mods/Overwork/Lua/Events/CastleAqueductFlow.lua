function EventPage0()
    local height = GetRealGlobal("Overwork.CastleSluice.Open") and 2 or GetRealGlobal("Overwork.CastleSluice.Level") or 0
    local name = Event.GetName()
    if name == "PoolSurface" then
        Event.SetAnimHeader(name, height > 0 and "Current" or "Still")
        Event.GetSprite(name).alpha = height > 0 and 0.88 or 0.43
        NewAudio.PlaySound("src", "castle_runnel", true, height > 0 and 0.24 or 0.10)
    elseif name == "WestOutflow" or name == "EastOutflow" then
        Event.GetSprite(name).alpha = height > 0 and 1 or 0
    else
        Event.GetSprite(name).alpha = height > 0 and 0.95 or 0.46
    end
end
