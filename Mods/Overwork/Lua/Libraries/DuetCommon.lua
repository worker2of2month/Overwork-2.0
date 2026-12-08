-- Helpers shared by the phase 2.5 duets (Libraries/Duet*.lua).
local pi = math.pi
local function aimX(a) return a.clamp(Player.x, -122, 122) end
local function aimY(a) return a.clamp(Player.y, -59, 59) end
-- On the return lap Hard doubles the last two gates.
local function doubleGate(difficulty, beat)
    return difficulty == 3 and beat >= 2
end
local irisTravel = {0, 25, 52}
-- The relay leaves the heart in its second colour: cyan dashes one more
-- front, orange is branded while it keeps moving.
local function relayClose(a, dir, vertical, lead)
    if a.soulColor() == "cyan" then
        a.wait(a.dashFront(dir, vertical, lead) + 0.14)
    else
        a.brands(2)
        a.wait(0.60)
    end
end

return {pi = pi, aimX = aimX, aimY = aimY, doubleGate = doubleGate, irisTravel = irisTravel, relayClose = relayClose}
