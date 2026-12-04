local forge="asgore_phase1/attack/forge/"
local axes={{1,0,180},{0,1,-90},{-1,0,0},{0,-1,90}}
local function unit(u) return math.max(0,math.min(1,u)) end
local function ease(u) u=unit(u); return u*u*(3-2*u) end

return function()
    local mark=CreateSprite(forge.."lane_arrow0","BelowPlayer")
    mark.Scale(0.8,0.8)
    mark.color32={255,220,116}
    mark.alpha=0
    local volley,shot={},nil

    function volley.prepare(side,now,lead,flight,exitTime)
        local dx,dy,angle=table.unpack(axes[side])
        local p=CreateProjectile(forge.."kiln_trident",0,0,"BelowPlayer")
        p.sprite.Scale(0.16,0.40)
        p.sprite.rotation=angle
        p.ppcollision=true
        shot={p=p,side=side,dx=dx,dy=dy,start=now,lead=lead,flight=flight,exitTime=exitTime,
              halfLength=p.sprite.width*0.16/2}
        mark.rotation=angle
        mark.MoveTo(Player.absx+dx*51,Player.absy+dy*51)
    end

    function volley.update(now,facing)
        if not shot then return end
        local p=shot.p
        local age=now-shot.start
        local flightAge=age-shot.lead
        if not p.isactive or flightAge>=shot.flight+shot.exitTime then
            if p.isactive then p.Remove() end
            shot=nil
            mark.alpha=0
            return
        end
        local exit=unit((flightAge-shot.flight)/shot.exitTime)
        local radius=68-6*ease(age/shot.lead)-74*ease(flightAge/shot.flight)-57*exit
        if flightAge>=0 then
            if not shot.live then p.SetVar("danger","trident");shot.live=true end
            if not shot.passedShield and radius<=24 then
                shot.passedShield=true
                if facing==shot.side then
                    p.Remove()
                    shot=nil
                    mark.alpha=0
                    return true
                end
            end
        end
        -- Radius measures the leading point. The rendered projectile carries
        -- its own native per-pixel collision mask through the entire flight.
        local centre=radius+shot.halfLength
        p.MoveTo(shot.dx*centre,shot.dy*centre)
        p.sprite.alpha=flightAge<0 and (0.45+0.55*ease(age/shot.lead)) or 1-ease(exit)
        mark.alpha=flightAge<0 and (0.45+0.50*math.abs(math.sin(age*12))) or 0
    end
    function volley.remove()
        if shot and shot.p.isactive then shot.p.Remove() end
        mark.Remove()
    end
    return volley
end
