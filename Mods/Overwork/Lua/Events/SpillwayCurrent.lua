local water

function EventPage0()
    local name = Event.GetName()
    water = Event.GetSprite(name).shader
    water.Set("Overworld", "spillway")
    local surface = name == "Foundation Spillway"
    water.SetFloat("archLayer", surface and 0 or 1)
    if surface then NewAudio.PlaySound("src", "castle_runnel", true, 0.18) end
end

function EventPage1()
    water.SetFloat("clock", Time.time)
end
