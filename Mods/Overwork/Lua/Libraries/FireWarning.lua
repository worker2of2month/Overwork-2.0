-- The marker owns its artwork so interrupting the wave also removes the frame.
-- rays: the number of sparks the impact will throw, shown as short spokes
-- around the frame (the first spoke points right, the rest evenly spaced).
return function(x, y, width, height, signScale, color, rays)
    local marker = CreateProjectile("empty", x, y, "ArenaClipped")
    marker.SetVar("type", "warning")
    local function part(image, dx, dy, sx, sy)
        local sprite = CreateSprite(image, "ArenaClipped")
        sprite.SetParent(marker.sprite)
        sprite.SetAnchor(0.5, 0.5)
        sprite.MoveTo(dx, dy)
        sprite.Scale(sx, sy)
        sprite.color = color
    end
    for _, sign in ipairs({-1, 1}) do
        part("px", 0, sign * (height / 2 - 1), width, 2)
        part("px", sign * (width / 2 - 1), 0, 2, height)
    end
    part("warning/warning_exclamation", 0, 0, signScale, signScale)
    for i = 1, rays or 0 do
        local angle = (i - 1) * 2 * math.pi / rays
        local reach = math.max(width, height) / 2 + 12
        local spoke = CreateSprite("px", "ArenaClipped")
        spoke.SetParent(marker.sprite)
        spoke.SetAnchor(0.5, 0.5)
        spoke.MoveTo(reach * math.cos(angle), reach * math.sin(angle))
        spoke.Scale(14, 1)
        spoke.rotation = math.deg(angle)
        spoke.color = color
        spoke.alpha = 0.7
    end
    return marker
end
