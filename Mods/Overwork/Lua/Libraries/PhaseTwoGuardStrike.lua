local function unit(t) return math.max(0,math.min(1,t)) end
local function ease(t) t=unit(t); return t*t*(3-2*t) end

return function(side, warning, travel, recovery)
    local fx=require("GreenFloweyStrike")(side)
    local wall = (side == 1 or side == 3) and Arena.width / 2 or Arena.height / 2
    local shieldRadius, windupReach = 24, 12
    local contact = 28/51 -- Fraction of the original flight time to the shield.
    local started=Time.time
    local blockedAt
    local strike={}
    function strike.update()
        local age=Time.time-started
        local prepare=unit(age/warning)
        local drive=unit((age-warning)/travel)
        local retreat=ease((age-warning-travel)/recovery)
        -- Grow out of the wall during the tell. The tip reaches the guard
        -- just over halfway through the lunge and the heart at full extension.
        local distance
        if drive <= contact then
            local emerged = windupReach * (1 - (1-prepare)^2)
            distance = wall - emerged - (wall-windupReach-shieldRadius)*(drive/contact)^2
        else
            distance = shieldRadius - (shieldRadius-1)*(drive-contact)/(1-contact) + (wall-1)*retreat
        end
        if blockedAt then
            local impactDrive=unit((blockedAt-warning)/travel)
            drive=impactDrive
            retreat=ease((age-blockedAt)/(warning+travel+recovery-blockedAt))
            distance=shieldRadius+(wall-shieldRadius)*retreat
        end
        strike.distance=distance
        fx.update(prepare,drive,retreat,distance,blockedAt~=nil)
    end
    function strike.block()
        blockedAt=Time.time-started
        strike.update()
    end
    strike.remove=fx.remove
    strike.update()
    return strike
end
