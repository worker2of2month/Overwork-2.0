function EventPage0() end

function EventPage1()
    local key = "UTPRmaster.Internal.OverworldSave.1"
    local previous = GetAlMightyGlobal(key)
    local start = Time.frameCount
    local presses = {
        [2]="Right", [3]="Confirm", [5]="Cancel",
        [7]="Down", [8]="Confirm", [10]="Cancel", [14]="Confirm"
    }
    Input = setmetatable({}, {__index=function(_, name)
        return presses[Time.frameCount-start] == name and 1 or 0
    end})
    General.Save()
    assert(Time.frameCount == start+3 and GetAlMightyGlobal(key) == previous)
    General.Save()
    assert(Time.frameCount == start+5 and GetAlMightyGlobal(key) == previous)
    Player.SetName("Ada")
    General.Save()
    local slot = GetAlMightyGlobal(key)
    assert(Time.frameCount == start+14 and slot ~= previous)
    assert(slot:find('"Ada"', 1, true) and tonumber(slot:match("\nplaytime ([^\n]+)")) > 0)
    print("save, return, cancel and second confirmation verified")
end
