function EventPage1()
    local runtime=getmetatable(_ENV).__index
    local name = Event.GetName()
    runtime.visits[name] = (runtime.visits[name] or 0) + 1
end

function EventPage2()
    local runtime=getmetatable(_ENV).__index
    runtime.autoVisits = (runtime.autoVisits or 0) + 1
end
