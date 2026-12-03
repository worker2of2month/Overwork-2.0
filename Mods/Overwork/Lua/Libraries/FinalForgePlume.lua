local P = require "TiredPatterns"
local ember = "asgore_phase2/strikes/ember"
local frames = {ember.."0", ember.."1", ember.."2"}

-- Each puff carries its own animated collision silhouette from the crack to the crest.
return function(x, floorY, crestY, direction, tall, index)
    local crack = P.prong(x, floorY, 18, 7, 0)
    crack.sprite.alpha = 0
    local puffs = {}
    local count = tall and 3 or 1
    for i = 1, count do
        local spread = tall and (i-2)*26 or 5
        puffs[i] = {
            release=(i-1)*.075, flight=(tall and .32 or .26) + .014*((index+i)%3),
            drift=direction*spread, curl=((index+i)%2 == 0 and 1 or -1)*6,
            scale=tall and (2.4-.17*(i-1)) or 1.85
        }
    end
    return function(t)
        if t < 0 then
            crack.sprite.alpha = .9*P.ease((t+1.38)/.3)
            return false
        end
        if crack.isactive then
            if t >= .36 then
                crack.Remove()
            else
                if crack.sprite.spritename == P.art.."prong_warning" then
                    crack.sprite.SetAnimation(P.prongFrames, .08)
                end
                crack.sprite.alpha = 1-P.ease((t-.17)/.19)
            end
        end
        for i = #puffs, 1, -1 do
            local puff = puffs[i]
            local age = t-puff.release
            if age >= puff.flight+.12 then
                if puff.p then puff.p.Remove() end
                table.remove(puffs, i)
            elseif age >= 0 then
                if not puff.p then
                    puff.p = P.piece(frames[1], x, floorY)
                    puff.p.ppcollision = true
                    puff.p.sprite.SetAnimation(frames, .065+.008*((index+i)%3))
                    puff.p.sprite.currentframe = 1+(index+i)%#frames
                end
                local u = math.min(age/puff.flight, 1)
                local lift = u*(1.38-.38*u)
                local dx = puff.drift*P.ease((u-.22)/.78) + puff.curl*math.sin(math.pi*u)^2
                local y = floorY + (crestY-floorY)*lift + math.max(0,age-puff.flight)*48
                puff.p.MoveTo(x+dx, y)
                local fade = P.ease((age-puff.flight)/.12)
                local size = puff.scale*(.48+.55*P.ease(age/.11)+.09*u)*(1-.25*fade)
                puff.p.sprite.Scale(puff.curl < 0 and -size or size, size)
                puff.p.sprite.rotation = puff.curl*2*math.sin(math.pi*u)-puff.drift*.55*u
                puff.p.sprite.color = {1, 1-.27*fade, 1-.45*fade}
                puff.p.sprite.alpha = 1-fade
                puff.p.SetVar("type", age >= .04 and fade < .6 and "stream" or false)
            end
        end
        return #puffs == 0
    end
end
